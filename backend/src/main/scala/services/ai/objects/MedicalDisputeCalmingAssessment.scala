package services.ai.objects

import io.circe.{Codec, Decoder, Encoder}
import io.circe.generic.semiauto.deriveCodec

enum CalmingEffect:
  case High
  case Medium
  case Low

object CalmingEffect:
  given Codec[CalmingEffect] = Codec.from(
    Decoder.decodeString.emap(value => values.find(_.toString.equalsIgnoreCase(value.trim)).toRight(s"未知安抚等级：$value")),
    Encoder.encodeString.contramap(_.toString)
  )

final case class MedicalDisputeCalmingAssessment(effect: CalmingEffect, patientReply: String, modelName: String)

object MedicalDisputeCalmingAssessment:
  given Codec.AsObject[MedicalDisputeCalmingAssessment] = deriveCodec
