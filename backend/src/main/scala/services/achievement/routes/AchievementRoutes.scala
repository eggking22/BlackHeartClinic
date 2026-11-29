package services.achievement.routes

import io.circe.generic.auto.*
import services.achievement.api.GetAchievementOverviewAPIMessage
import services.achievement.objects.AchievementOverview
import services.system.api.{ApiServiceMessages, RegisteredAPIMessage}

object AchievementRoutes:
  val apiMessages: ApiServiceMessages = ApiServiceMessages(
    "achievement",
    List(RegisteredAPIMessage.query[GetAchievementOverviewAPIMessage, AchievementOverview])
  )
