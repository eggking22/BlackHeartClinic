// 接诊状态枚举：描述一次接诊当前处于哪个流程阶段。
package services.patient.objects

import io.circe.{Codec, Decoder, Encoder}

enum VisitState:
  case Waiting
  case InProgress
  case Completed
  case Referred
  case Abandoned

object VisitState:
  def fromString(value: String): Either[String, VisitState] =
    values.find(_.toString.equalsIgnoreCase(value.trim)).toRight(s"未知接诊状态：$value")

  given Codec[VisitState] = Codec.from(
    Decoder.decodeString.emap(fromString),
    Encoder.encodeString.contramap(_.toString)
  )
