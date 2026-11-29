package services.patient.objects
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class FollowUpRecord(day: Int)
object FollowUpRecord:
  given Codec.AsObject[FollowUpRecord] = deriveCodec
