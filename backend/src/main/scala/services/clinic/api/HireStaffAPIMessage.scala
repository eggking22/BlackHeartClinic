package services.clinic.api

import cats.effect.IO
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.clinic.objects.{Staff, StaffRole}
import services.clinic.tables.StaffTable
import services.system.HttpError
import services.system.api.APIMessage

import java.sql.Connection
import java.util.UUID

final case class HireStaffAPIMessage(gameId: String, role: StaffRole) extends APIMessage[Staff]:
  override def plan(connection: Connection): IO[Staff] =
    val normalizedGameId = gameId.trim
    if normalizedGameId.isEmpty then IO.raiseError(HttpError.BadRequest("游戏 ID 不能为空。"))
    else
      role match
        case StaffRole.Nurse | StaffRole.SecurityGuard =>
          val staff = Staff(
            id = s"staff-${UUID.randomUUID()}",
            name = if role == StaffRole.Nurse then "诊所护士" else "诊所保安",
            role = role,
            dailySalary = BigDecimal(100),
            ability = if role == StaffRole.SecurityGuard then 10 else 0,
            communicationAbility = if role == StaffRole.Nurse then 10 else 0,
            satisfaction = 100,
            active = true
          )
          StaffTable.create(connection, normalizedGameId, staff).as(staff)
        case _ => IO.raiseError(HttpError.BadRequest("目前仅可雇佣护士或保安。"))

object HireStaffAPIMessage:
  given Codec.AsObject[HireStaffAPIMessage] = deriveCodec
