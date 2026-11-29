// 接诊流程拥有谈话与病例的关系；结果存在即已结算，回访存在即已回访。
package services.patient.objects

import services.consultation.objects.{Consultation, DialogueMessage, TreatmentEvaluation}

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.patient.objects.PatientEmotion

final case class PatientVisit(
    consultation: Consultation,
    caseId: String,
    state: VisitState,
    outcome: Option[ConsultationOutcome] = None,
    followUp: Option[FollowUpRecord] = None
):
  def id: String = consultation.id
  def patientId: String = consultation.patientId
  def emotion: PatientEmotion = consultation.emotion
  def dialogueHistory: List[DialogueMessage] = consultation.dialogueHistory
  def dialogueCount: Int = dialogueHistory.size
  def settled: Boolean = outcome.nonEmpty
  def closedDay: Option[Int] = outcome.map(_.day)
  def followUpCompleted: Boolean = followUp.nonEmpty
  def treatmentEvaluation: Option[TreatmentEvaluation] = outcome.flatMap(_.treatmentEvaluation)
  def cashChange: BigDecimal = outcome.fold(BigDecimal(0))(_.cashChange)
  def reputationChange: Double = outcome.fold(0.0)(_.reputationChange)

object PatientVisit:
  given Codec.AsObject[PatientVisit] = deriveCodec
