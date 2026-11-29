package services.achievement.tables

import cats.effect.IO
import services.system.database.JdbcSupport

import java.sql.Connection
import java.time.OffsetDateTime
import java.util.UUID

object AchievementTable:
  private val unlockSql =
    "insert into game_achievements (id, game_id, achievement_id, unlocked_at) values (?, ?, ?, ?) on conflict (game_id, achievement_id) do nothing"

  // 供后续成就判定器调用；重复解锁不会重复写入。
  def unlock(connection: Connection, gameId: String, achievementId: String): IO[Unit] =
    JdbcSupport.update(connection, unlockSql) { statement =>
      statement.setString(1, s"achievement-${UUID.randomUUID()}")
      statement.setString(2, gameId)
      statement.setString(3, achievementId)
      statement.setObject(4, OffsetDateTime.now())
    }.map(_ => ())

  private val findUnlockedIdsSql = "select achievement_id from game_achievements where game_id = ? order by unlocked_at, id"

  def findUnlockedIds(connection: Connection, gameId: String): IO[List[String]] =
    JdbcSupport.query(connection, findUnlockedIdsSql)(_.setString(1, gameId))(_.getString("achievement_id"))
