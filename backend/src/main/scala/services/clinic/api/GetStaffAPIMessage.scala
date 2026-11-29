package services.clinic.api

import cats.effect.IO
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.clinic.objects.Staff
import services.clinic.tables.StaffTable
import services.system.api.APIMessage

import java.sql.Connection

final case class GetStaffAPIMessage(gameId: String) extends APIMessage[List[Staff]]:
  override def plan(connection: Connection): IO[List[Staff]] =
    StaffTable.findByGameId(connection, gameId.trim)

object GetStaffAPIMessage:
  given Codec.AsObject[GetStaffAPIMessage] = deriveCodec
