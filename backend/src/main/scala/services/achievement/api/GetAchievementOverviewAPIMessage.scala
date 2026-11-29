package services.achievement.api

import cats.effect.IO
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.achievement.objects.AchievementOverview
import services.achievement.tables.AchievementTable
import services.achievement.utils.AchievementCatalog
import services.game.tables.GameStateTable
import services.system.HttpError
import services.system.api.APIMessage

import java.sql.Connection

final case class GetAchievementOverviewAPIMessage(gameId: String) extends APIMessage[AchievementOverview]:
  override def plan(connection: Connection): IO[AchievementOverview] =
    GameStateTable.findById(connection, gameId.trim).flatMap {
      case None => IO.raiseError(HttpError.NotFound(s"未找到游戏：${gameId.trim}"))
      case Some(_) => AchievementTable.findUnlockedIds(connection, gameId.trim).map(unlocked =>
        AchievementOverview(gameId.trim, AchievementCatalog.entries, unlocked)
      )
    }

object GetAchievementOverviewAPIMessage:
  given Codec.AsObject[GetAchievementOverviewAPIMessage] = deriveCodec
