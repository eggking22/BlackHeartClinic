package services.world.tables

import cats.effect.IO
import io.circe.parser.decode
import io.circe.syntax.*
import services.system.HttpError
import services.system.database.JdbcSupport
import services.world.objects.ClinicWorldState

import java.sql.Connection

object WorldStateTable:
  private val findSql = "select state_json from clinic_world_states where game_id = ?"
  private val upsertSql =
    """
      |insert into clinic_world_states (game_id, state_json, updated_at)
      |values (?, ?, now())
      |on conflict (game_id) do update set state_json = excluded.state_json, updated_at = now()
      |""".stripMargin
  private val deleteSql = "delete from clinic_world_states where game_id = ?"

  def find(connection: Connection, gameId: String): IO[Option[ClinicWorldState]] =
    JdbcSupport.queryOne(connection, findSql)(_.setString(1, gameId)) { rs =>
      decode[ClinicWorldState](rs.getString("state_json")).fold(
        error => throw HttpError.Conflict(s"诊所世界存档损坏：${error.getMessage}"),
        identity
      )
    }

  def save(connection: Connection, gameId: String, state: ClinicWorldState): IO[Unit] =
    JdbcSupport.update(connection, upsertSql) { statement =>
      statement.setString(1, gameId)
      statement.setString(2, state.asJson.noSpaces)
    }.map(_ => ())

  def delete(connection: Connection, gameId: String): IO[Unit] =
    JdbcSupport.update(connection, deleteSql)(_.setString(1, gameId)).map(_ => ())
