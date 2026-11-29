package services.event.objects

import io.circe.{Codec, Decoder, Encoder}

enum MedicalDisputeCause:
  case Attitude
  case MedicinePrice
  case UncuredDisease

object MedicalDisputeCause:
  given Codec[MedicalDisputeCause] = Codec.from(
    Decoder.decodeString.emap(value => values.find(_.toString.equalsIgnoreCase(value.trim)).toRight(s"未知医闹原因：$value")),
    Encoder.encodeString.contramap(_.toString)
  )
