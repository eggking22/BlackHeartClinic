// 患者离场结算：收入只包括药品销售和基于沟通态度的小费。
package services.consultation.utils

import services.patient.objects.{PatientVisit, VisitState}

import cats.effect.IO
import cats.syntax.all.*
import services.consultation.objects.{DialogueMessage, PlayerAttitude, TreatmentEvaluation}
import services.consultation.tables.{ConsultationTable, DialogueMessageTable, PatientCaseTable, PlayerTextAnalysisTable, PrescriptionItemTable}
import services.clinic.objects.StaffRole
import services.clinic.tables.StaffTable
import services.economy.objects.{LedgerTransaction, LedgerTransactionType}
import services.economy.tables.LedgerTable
import services.economy.utils.Money
import services.event.calculators.MedicalDisputeCalculator
import services.event.objects.{EventRiskLevel, EventType, GameEvent}
import services.event.tables.EventTable
import services.game.tables.GameStateTable
import services.pharmacy.tables.{DiseaseMedicineTable, InventoryTable}
import services.patient.tables.PatientTable
import services.reputation.utils.ReputationOperations
import services.system.HttpError
import services.testing.MedicalDisputeTestScenario

import java.sql.Connection
import java.time.OffsetDateTime
import java.util.UUID

object ConsultationSettlement:
  final case class SettlementOutcome(departureMessage: Option[DialogueMessage], nurseGuidance: Option[DialogueMessage], medicalDispute: Option[GameEvent], stockShortage: Boolean)

  private val noExtraDepartureMessage = SettlementOutcome(None, None, None, stockShortage = false)

  def settleIfNeeded(connection: Connection, consultationId: String): IO[SettlementOutcome] =
    ConsultationTable.findById(connection, consultationId).flatMap {
      case Some(consultation) if consultation.settled => IO.pure(noExtraDepartureMessage)
      case Some(consultation) => settle(connection, consultation)
      case None => IO.raiseError(HttpError.NotFound(s"未找到接诊记录：$consultationId"))
    }

  private def settle(connection: Connection, consultation: PatientVisit): IO[SettlementOutcome] =
    for
      gameId <- ConsultationTable.findGameIdById(connection, consultation.id).flatMap {
        case Some(value) => IO.pure(value)
        case None => IO.raiseError(HttpError.NotFound(s"未找到接诊所属游戏：${consultation.id}"))
      }
      game <- GameStateTable.findById(connection, gameId).flatMap {
        case Some(value) => IO.pure(value)
        case None => IO.raiseError(HttpError.NotFound(s"未找到游戏：$gameId"))
      }
      prescriptions <- PrescriptionItemTable.findByConsultationId(connection, consultation.id)
      stockSufficient <- InventoryTable.hasSufficientStock(connection, gameId, prescriptions.map(item => item.medicine.id -> item.quantity))
      stockShortage = prescriptions.nonEmpty && !stockSufficient
      effectivePrescriptions = if stockShortage then Nil else prescriptions
      shortageDeparture = if stockShortage then Some(DialogueMessage("patient", NoPrescriptionDepartureLines.randomLine(), OffsetDateTime.now().toString)) else None
      analyses <- PlayerTextAnalysisTable.findByConsultationId(connection, consultation.id)
      patientCase <- PatientCaseTable.findById(connection, consultation.caseId).flatMap(_.fold(IO.raiseError(HttpError.NotFound(s"未找到病例：${consultation.caseId}")))(IO.pure))
      patient <- PatientTable.findById(connection, consultation.patientId).flatMap(_.fold(IO.raiseError(HttpError.NotFound(s"未找到患者：${consultation.patientId}")))(IO.pure))
      matchedMedicineIds <- DiseaseMedicineTable.findMedicinesByDiseaseId(connection, patientCase.disease.id).map(_.map(_.id).toSet)
      treatmentMatched = effectivePrescriptions.nonEmpty && matchedMedicineIds.nonEmpty && effectivePrescriptions.forall(item => matchedMedicineIds.contains(item.medicine.id))
      treatmentEvaluation = TreatmentEvaluation(
        matched = treatmentMatched,
        reputationDelta = 0.0,
        reason = if stockShortage then "药房库存不足，处方作废，患者未获药离场。" else if treatmentMatched then "开具药品与病例匹配，可参与康复回访。" else "开具药品与病例不匹配，无法参与康复回访。"
      )
      (reputationDelta, reputationReason) = ReputationOperations.departureDelta(effectivePrescriptions.nonEmpty, analyses.lastOption.map(_.attitude))
      medicineIncome = Money.round(effectivePrescriptions.map(item => item.medicine.price.salePrice * item.quantity).sum)
      furnitureBonus <- services.world.utils.FurnitureRules.load(connection, gameId)
      tip = furnitureBonus.tip(Money.round(medicineIncome * tipRate(analyses.lastOption.map(_.attitude))))
      cashChange = Money.round(medicineIncome + tip)
      employees <- StaffTable.findByGameId(connection, gameId)
      hasNurse = effectivePrescriptions.nonEmpty && employees.exists(employee => employee.active && employee.role == StaffRole.Nurse)
      nurseGuidance = if hasNurse then Some(DialogueMessage("nurse", "护士已为患者说明用药方法与后续注意事项。", OffsetDateTime.now().toString)) else None
      finalReputationDelta = reputationDelta + (if hasNurse then 0.2 else 0.0)
      finalReputationReason = if hasNurse then s"$reputationReason；护士完成用药指导" else reputationReason
      _ <- effectivePrescriptions.traverse_(item => InventoryTable.consumeMedicine(connection, gameId, item.medicine.id, item.quantity))
      _ <- if stockShortage then PrescriptionItemTable.deleteByConsultationId(connection, consultation.id) else IO.unit
      _ <- shortageDeparture.traverse_(message => DialogueMessageTable.append(connection, consultation.id, message))
      _ <- nurseGuidance.traverse_(message => DialogueMessageTable.append(connection, consultation.id, message))
      updatedGame = game.copy(
        cash = Money.round(game.cash + cashChange),
        updatedAt = OffsetDateTime.now()
      )
      _ <- GameStateTable.update(connection, updatedGame)
      _ <- ReputationOperations.applyDelta(connection, updatedGame, finalReputationDelta, finalReputationReason)
      _ <- appendIfPositive(connection, gameId, game.currentDay, LedgerTransactionType.MedicineSale, medicineIncome, s"患者 ${patient.name} 购药")
      _ <- appendIfPositive(connection, gameId, game.currentDay, LedgerTransactionType.PatientTip, tip, s"患者 ${patient.name} 小费")
      _ <- ConsultationTable.update(connection, consultation.copy(
        outcome = Some(services.patient.objects.ConsultationOutcome(game.currentDay, cashChange, finalReputationDelta, Some(treatmentEvaluation)))
      ))
      _ <- PatientCaseTable.updateStatus(connection, consultation.caseId, services.consultation.objects.CaseStatus.Completed)
      testRandom = MedicalDisputeTestScenario.randomOverrideFor(game.playerName)
      generated = testRandom.fold(MedicalDisputeCalculator.tryCreate(consultation.id, patient, patientCase, effectivePrescriptions, furnitureBonus.effectiveReputation(game.reputationScore), analyses.lastOption.map(_.attitude)))(random => MedicalDisputeCalculator.tryCreate(consultation.id, patient, patientCase, effectivePrescriptions, furnitureBonus.effectiveReputation(game.reputationScore), analyses.lastOption.map(_.attitude), random))
      dispute <- generated match
        case None => IO.pure(None)
        case Some(value) =>
          val event = GameEvent(s"event-${UUID.randomUUID()}", EventType.MedicalDispute, s"医闹：${value.cause}", value.openingText, EventRiskLevel.High, resolved = false)
          EventTable.create(connection, gameId, event).as(Some(event))
    yield SettlementOutcome(shortageDeparture, nurseGuidance, dispute, stockShortage)

  private def tipRate(attitude: Option[PlayerAttitude]): BigDecimal = attitude match
    case Some(PlayerAttitude.Polite) => BigDecimal("0.15")
    case Some(PlayerAttitude.Neutral) => BigDecimal("0.07")
    case _ => BigDecimal(0)

  private def appendIfPositive(
      connection: Connection,
      gameId: String,
      day: Int,
      transactionType: String,
      amount: BigDecimal,
      description: String
  ): IO[Unit] =
    if amount <= 0 then IO.unit
    else LedgerTable.append(connection, LedgerTransaction(s"ledger-${UUID.randomUUID()}", gameId, transactionType, amount, day, description))
