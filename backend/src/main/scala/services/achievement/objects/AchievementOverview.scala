package services.achievement.objects

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class AchievementOverview(
    gameId: String,
    entries: List[AchievementCatalogEntry],
    unlockedAchievementIds: List[String]
)

object AchievementOverview:
  given Codec.AsObject[AchievementOverview] = deriveCodec
