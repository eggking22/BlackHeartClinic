package services.event.objects

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.ai.objects.MedicalDisputeCalmingAssessment

final case class MedicalDisputeResolution(event: GameEvent, calmingAssessment: MedicalDisputeCalmingAssessment, message: String, reputationDelta: Double, cashLoss: BigDecimal, terminal: Boolean)

object MedicalDisputeResolution:
  given Codec.AsObject[MedicalDisputeResolution] = deriveCodec
