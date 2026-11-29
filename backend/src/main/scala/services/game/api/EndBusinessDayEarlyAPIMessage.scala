// 提前结束营业：仅在营业时段且没有进行中接诊时，直接进入当天结算。
package services.game.api

import cats.effect.IO
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.game.objects.GameState
import services.game.utils.GameStateOperations
import services.system.api.APIMessage

import java.sql.Connection

final case class EndBusinessDayEarlyAPIMessage(gameId: String) extends APIMessage[GameState]:
  override def plan(connection: Connection): IO[GameState] =
    GameStateOperations.endBusinessDayEarly(connection, gameId)

object EndBusinessDayEarlyAPIMessage:
  given Codec.AsObject[EndBusinessDayEarlyAPIMessage] = deriveCodec
