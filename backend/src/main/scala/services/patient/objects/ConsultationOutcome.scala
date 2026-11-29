package services.patient.objects
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.consultation.objects.TreatmentEvaluation

/** 存在结果即表示已结算，包括没有收入的离场。 */
final case class ConsultationOutcome(day: Int, cashChange: BigDecimal, reputationChange: Double, treatmentEvaluation: Option[TreatmentEvaluation])
object ConsultationOutcome:
  given Codec.AsObject[ConsultationOutcome] = deriveCodec
