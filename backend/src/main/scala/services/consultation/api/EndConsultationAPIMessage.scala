// 医生点击结束：以固定医生台词调用 AI，先保存患者的离场回应与态度分析，再关闭文字接诊。
package services.consultation.api
import services.consultation.objects.apiTypes.ConsultationEndReason

import services.patient.objects.{PatientVisit, VisitState}

import cats.effect.IO
import cats.syntax.all.*
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.consultation.objects.{DialogueMessage}
import services.consultation.objects.apiTypes.EndConsultationResponse
import services.consultation.tables.{ConsultationTable, DialogueMessageTable, PrescriptionItemTable}
import services.consultation.utils.{ConsultationSettlement, NoPrescriptionDepartureLines}
import services.system.HttpError
import services.system.api.APIMessage

import java.sql.Connection
import java.time.OffsetDateTime

final case class EndConsultationAPIMessage(
    consultationId: String
) extends APIMessage[EndConsultationResponse]:
  override def plan(connection: Connection): IO[EndConsultationResponse] =
    val normalizedConsultationId = consultationId.trim
    if normalizedConsultationId.isEmpty then IO.raiseError(HttpError.BadRequest("接诊 ID 不能为空。"))
    else
      for
        consultation <- ConsultationTable.findById(connection, normalizedConsultationId).flatMap {
          case Some(value) => IO.pure(value)
          case None => IO.raiseError(HttpError.NotFound(s"未找到接诊记录：$normalizedConsultationId"))
        }
        _ <- if consultation.state == VisitState.InProgress then IO.unit
        else IO.raiseError(HttpError.Conflict("当前接诊不处于进行中状态。"))
        shoppingList <- PrescriptionItemTable.findByConsultationId(connection, normalizedConsultationId)
        result <- if shoppingList.isEmpty then
          closeWithoutPrescription(connection, consultation)
        else closeWithAi(connection, normalizedConsultationId)
      yield result

  private def closeWithoutPrescription(connection: Connection, consultation: PatientVisit): IO[EndConsultationResponse] =
    val now = OffsetDateTime.now().toString
    val doctorMessage = DialogueMessage("player", EndConsultationAPIMessage.doctorEndingText, now)
    val patientMessage = DialogueMessage("patient", NoPrescriptionDepartureLines.randomLine(), now)
    val ended = consultation.copy(
      state = VisitState.Abandoned
    )
    for
      _ <- DialogueMessageTable.append(connection, consultation.id, doctorMessage)
      _ <- DialogueMessageTable.append(connection, consultation.id, patientMessage)
      _ <- ConsultationTable.update(connection, ended)
      settlement <- ConsultationSettlement.settleIfNeeded(connection, consultation.id)
    yield EndConsultationResponse(
      playerMessage = doctorMessage,
      patientMessage = patientMessage,
      analysis = None,

      endReason = ConsultationEndReason.DoctorEnded,
      shoppingList = Nil,
      nurseGuidance = None,
      medicalDispute = settlement.medicalDispute,
      stockShortage = false,
      modelName = "static-no-prescription"
    )

  private def closeWithAi(connection: Connection, consultationId: String): IO[EndConsultationResponse] =
    for
      dialogue <- SubmitPlayerTextAPIMessage(consultationId, EndConsultationAPIMessage.doctorEndingText).plan(connection)
      patientMessage <- IO.fromOption(dialogue.patientMessage)(HttpError.Conflict("结束接诊时未生成患者离场话术。"))
      _ <- ConsultationTable.findById(connection, consultationId).flatMap {
        case Some(visit) if visit.state == VisitState.InProgress =>
          ConsultationTable.update(connection, visit.copy(state = VisitState.Abandoned))
        case _ => IO.unit
      }
      settlement <- ConsultationSettlement.settleIfNeeded(connection, consultationId)
      shoppingList <- PrescriptionItemTable.findByConsultationId(connection, consultationId)
    yield EndConsultationResponse(
      playerMessage = dialogue.playerMessage,
      patientMessage = settlement.departureMessage.getOrElse(patientMessage),
      analysis = Some(dialogue.analysis),

      endReason = ConsultationEndReason.DoctorEnded,
      shoppingList = shoppingList,
      nurseGuidance = settlement.nurseGuidance,
      medicalDispute = dialogue.medicalDispute.orElse(settlement.medicalDispute),
      stockShortage = dialogue.stockShortage || settlement.stockShortage,
      modelName = dialogue.modelName
    )

object EndConsultationAPIMessage:
  private val doctorEndingText = "你走吧，下一位。"

  given Codec.AsObject[EndConsultationAPIMessage] = deriveCodec
