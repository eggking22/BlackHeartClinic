// 单次谈话内容快照；day 固定为谈话创建日，流程与结算由 PatientVisit 管理。
package services.consultation.objects

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.patient.objects.PatientEmotion

final case class Consultation(
    id: String,
    patientId: String,
    emotion: PatientEmotion,
    dialogueHistory: List[DialogueMessage],
    day: Int
)

object Consultation:
  given Codec.AsObject[Consultation] = deriveCodec
