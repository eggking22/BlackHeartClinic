package services.event.api

import cats.effect.IO
import cats.syntax.all.*
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.ai.api.EvaluateMedicalDisputeCalmingAPIMessage
import services.ai.objects.{CalmingEffect, MedicalDisputeCalmingAssessment}
import services.achievement.tables.AchievementTable
import services.clinic.calculators.SecurityCalculator
import services.clinic.tables.StaffTable
import services.economy.objects.{LedgerTransaction, LedgerTransactionType}
import services.economy.tables.LedgerTable
import services.event.objects.{EventType, GameEvent, MedicalDisputeResolution}
import services.event.tables.EventTable
import services.game.objects.GameSessionRecord
import services.game.tables.GameStateTable
import services.reputation.utils.ReputationOperations
import services.system.HttpError
import services.system.api.APIMessage

import java.sql.Connection
import java.time.OffsetDateTime
import java.util.UUID
import scala.util.Random

final case class ResolveMedicalDisputeAPIMessage(eventId: String, calmingText: String, timedOut: Boolean) extends APIMessage[MedicalDisputeResolution]:
  override def plan(connection: Connection): IO[MedicalDisputeResolution] =
    if eventId.trim.isEmpty then IO.raiseError(HttpError.BadRequest("医闹事件 ID 不能为空。"))
    else if calmingText.trim.isEmpty && !timedOut then IO.raiseError(HttpError.BadRequest("请先输入安抚话术。"))
    else for
      event <- EventTable.findById(connection, eventId.trim).flatMap(_.fold(IO.raiseError[GameEvent](HttpError.NotFound("未找到医闹事件。")))(IO.pure))
      _ <- if event.eventType == EventType.MedicalDispute && !event.resolved then IO.unit else IO.raiseError(HttpError.Conflict("该医闹事件已处理。"))
      gameId <- EventTable.findGameIdById(connection, event.id).flatMap(_.fold(IO.raiseError[String](HttpError.NotFound("未找到事件所属存档。")))(IO.pure))
      game <- GameStateTable.findById(connection, gameId).flatMap(_.fold(IO.raiseError[GameSessionRecord](HttpError.NotFound("未找到存档。")))(IO.pure))
      staff <- StaffTable.findByGameId(connection, gameId)
      assessment <- if timedOut then IO.pure(MedicalDisputeCalmingAssessment(CalmingEffect.Low, "患者没有等到回应，情绪进一步失控。", "timeout")) else EvaluateMedicalDisputeCalmingAPIMessage(event.description, calmingText).plan(connection)
      bonus <- services.world.utils.FurnitureRules.load(connection, gameId)
      result <- resolve(connection, event, game, bonus.effectiveReputation(game.reputationScore), SecurityCalculator.totalSecurityPower(staff), assessment)
      _ <- EventTable.update(connection, result.event)
    yield result

  private def resolve(connection: Connection, event: GameEvent, game: GameSessionRecord, effectiveReputation: Double, securityPower: Int, assessment: MedicalDisputeCalmingAssessment): IO[MedicalDisputeResolution] =
    val random = new Random()
    val calmed = random.nextDouble() < calmingProbability(effectiveReputation, assessment.effect)
    if calmed then IO.pure(MedicalDisputeResolution(event.copy(resolved = true), assessment, s"${assessment.patientReply} 医闹被成功制止。", 0, BigDecimal(0), false))
    else random.nextDouble() match
      case value if value < 0.60 =>
        ReputationOperations.applySpecialEvent(connection, game.id, -2, "医闹骂街").as(MedicalDisputeResolution(event.copy(resolved = true), assessment, s"${assessment.patientReply} 患者在门口大声辱骂，诊所声誉下降。", -2, BigDecimal(0), false))
      case value if value < 0.90 =>
        val loss = if stopped(effectiveReputation, securityPower) then BigDecimal(0) else if reduced(effectiveReputation, securityPower) then BigDecimal(250) else BigDecimal(500)
        val message = if loss == 0 then "保安及时制止打砸，诊所没有财产损失。" else if loss == 250 then "保安没能完全阻止打砸，但将财产损失降至 ¥250。" else "患者打砸诊室，造成 ¥500 财产损失。"
        applyLoss(connection, game, loss) *> IO.pure(MedicalDisputeResolution(event.copy(resolved = true), assessment, s"${assessment.patientReply} $message", 0, loss, false))
      case _ =>
        if stopped(effectiveReputation, securityPower) then IO.pure(MedicalDisputeResolution(event.copy(resolved = true), assessment, s"${assessment.patientReply} 保安及时控制住患者，未发生伤人事件。", 0, BigDecimal(0), false))
        else if reduced(effectiveReputation, securityPower) then IO.pure(MedicalDisputeResolution(event.copy(resolved = true), assessment, s"${assessment.patientReply} 保安没能完全阻止冲突，诊所人员受伤但存活。", 0, BigDecimal(0), false))
        else
          val terminal = random.nextDouble() < 0.10
          val updated = if terminal then game.copy(bankrupt = true, updatedAt = OffsetDateTime.now()) else game
          (if terminal then GameStateTable.update(connection, updated) *> AchievementTable.unlock(connection, game.id, "E2") else IO.unit) *>
            IO.pure(MedicalDisputeResolution(event.copy(resolved = true), assessment, if terminal then s"${assessment.patientReply} 冲突升级为严重伤人事件，诊所被迫停业。" else s"${assessment.patientReply} 冲突中有人受伤，但诊所仍勉强维持营业。", 0, BigDecimal(0), terminal))

  private def applyLoss(connection: Connection, game: GameSessionRecord, loss: BigDecimal): IO[Unit] =
    if loss <= 0 then IO.unit
    else GameStateTable.update(connection, game.copy(cash = game.cash - loss, updatedAt = OffsetDateTime.now())) *>
      LedgerTable.append(connection, LedgerTransaction(s"ledger-${UUID.randomUUID()}", game.id, LedgerTransactionType.FacilityExpansion, loss, game.currentDay, "医闹财产损失"))

  private def stopped(reputation: Double, securityPower: Int): Boolean = securityPower > 0 && (reputation > 40 || 49 - reputation < securityPower)
  private def reduced(reputation: Double, securityPower: Int): Boolean = securityPower > 0 && 49 - reputation <= 2 * securityPower

  private def calmingProbability(reputation: Double, effect: CalmingEffect): Double =
    val base = effect match
      case CalmingEffect.High => 0.70
      case CalmingEffect.Medium => 0.40
      case CalmingEffect.Low => 0.15
    (base + reputation.max(0).min(100) / 500.0).min(0.90)

object ResolveMedicalDisputeAPIMessage:
  given Codec.AsObject[ResolveMedicalDisputeAPIMessage] = deriveCodec
