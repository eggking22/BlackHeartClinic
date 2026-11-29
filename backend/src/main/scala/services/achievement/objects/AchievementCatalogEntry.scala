// 成就与结局目录：仅描述展示和未来判定规则，不在此处执行判定。
package services.achievement.objects

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class AchievementCatalogEntry(
    id: String,
    title: String,
    description: String,
    category: String,
    timing: String
)

object AchievementCatalogEntry:
  given Codec.AsObject[AchievementCatalogEntry] = deriveCodec
