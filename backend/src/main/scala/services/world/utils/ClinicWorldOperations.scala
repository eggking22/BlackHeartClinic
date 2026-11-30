package services.world.utils

import cats.effect.IO
import services.economy.objects.{LedgerTransaction, LedgerTransactionType}
import services.economy.tables.LedgerTable
import services.economy.utils.Money
import services.game.calculators.GameClock
import services.game.tables.GameStateTable
import services.system.HttpError
import services.world.objects.*
import services.world.tables.WorldStateTable

import java.sql.Connection
import java.time.Instant
import java.util.UUID

object ClinicWorldOperations:
  private val minimumX = -9
  private val maximumXExclusive = 9
  private val minimumZ = 0
  private val maximumZExclusive = 12
  private val allowedStages = Set("walking", "queue", "seated")

  def load(connection: Connection, gameId: String): IO[ClinicWorldState] =
    requireGame(connection, gameId).flatMap(_ => stateOrInitial(connection, gameId))

  // 客户端只能写回视觉状态；地块集合必须保持与后端一致，防止绕过购买扣费。
  def save(connection: Connection, gameId: String, submitted: ClinicWorldState): IO[ClinicWorldState] =
    for
      _ <- requireGame(connection, gameId)
      existing <- stateOrInitial(connection, gameId)
      _ <- if sameLayout(existing, submitted) then IO.unit else IO.raiseError(HttpError.Conflict("地块布局只能通过购买或撤销接口变更。"))
      normalized <- normalize(submitted.copy(tiles = existing.tiles, history = existing.history))
      _ <- WorldStateTable.save(connection, gameId, normalized)
    yield normalized

  def purchase(connection: Connection, gameId: String, cell: WorldCell): IO[WorldPurchaseResult] =
    for
      game <- requireGame(connection, gameId)
      state <- stateOrInitial(connection, gameId)
      _ <- if canAdd(state.tiles.toSet, cell) then IO.unit else IO.raiseError(HttpError.Conflict("位置不合法：只能购买与诊所相邻的东、西或南侧地块。"))
      cost = BigDecimal((state.history.size + 1) * 100)
      _ <- if game.cash >= cost then IO.unit else IO.raiseError(HttpError.Conflict(s"资金不足：该地块需要 ¥$cost，当前现金 ¥${game.cash}。"))
      now = Instant.now().toString
      next = state.copy(tiles = state.tiles :+ cell, history = state.history :+ cell, savedAt = now)
      _ <- LedgerTable.append(connection, LedgerTransaction(s"ledger-${UUID.randomUUID()}", gameId, LedgerTransactionType.FacilityExpansion, cost, game.currentDay, s"购买扩建地块 (${cell.x}, ${cell.z})"))
      updated = game.copy(cash = Money.round(game.cash - cost), updatedAt = java.time.OffsetDateTime.parse(now))
      _ <- GameStateTable.update(connection, updated)
      _ <- WorldStateTable.save(connection, gameId, next)
    yield WorldPurchaseResult(updated.cash, cost, next)

  // 撤销只允许最后购买的地块，且按原价格全额退回，保持玩家操作可逆。
  def undo(connection: Connection, gameId: String): IO[WorldPurchaseResult] =
    for
      game <- requireGame(connection, gameId)
      state <- stateOrInitial(connection, gameId)
      cell <- state.history.lastOption.fold[IO[WorldCell]](IO.raiseError(HttpError.Conflict("没有可撤销的扩建。")))(IO.pure)
      _ <- if state.furniture.exists(i => !i.stored && FurnitureRules.spec(i).nonEmpty && !FurnitureRules.legal(i, state.copy(tiles = state.tiles.filterNot(_ == cell)))) then IO.raiseError(HttpError.Conflict("请先收纳该地块上的家具。")) else IO.unit
      refund = BigDecimal(state.history.size * 100)
      now = Instant.now().toString
      next = state.copy(tiles = state.tiles.filterNot(_ == cell), history = state.history.dropRight(1), savedAt = now)
      _ <- LedgerTable.append(connection, LedgerTransaction(s"ledger-${UUID.randomUUID()}", gameId, LedgerTransactionType.FacilityExpansionRefund, refund, game.currentDay, s"撤销扩建地块 (${cell.x}, ${cell.z})"))
      updated = game.copy(cash = Money.round(game.cash + refund), updatedAt = java.time.OffsetDateTime.parse(now))
      _ <- GameStateTable.update(connection, updated)
      _ <- WorldStateTable.save(connection, gameId, next)
    yield WorldPurchaseResult(updated.cash, refund, next)

  def advanceTime(connection: Connection, gameId: String, minutes: Int): IO[WorldClockState] =
    if minutes <= 0 || minutes > 120 then IO.raiseError(HttpError.BadRequest("单次交互推进时间必须在 1 到 120 分钟之间。"))
    else requireGame(connection, gameId).flatMap { game =>
      if game.currentMinute < GameClock.businessStartMinute || GameClock.hasBusinessEnded(game.currentMinute) then
        IO.raiseError(HttpError.Conflict("当前不在营业时间，不能推进接诊时间。"))
      else
        val updated = game.copy(
          currentMinute = (game.currentMinute + minutes).min(GameClock.businessEndMinute),
          updatedAt = java.time.OffsetDateTime.now()
        )
        GameStateTable.update(connection, updated).as(WorldClockState(updated.currentDay, updated.currentMinute))
    }

  private def requireGame(connection: Connection, gameId: String) =
    GameStateTable.findById(connection, gameId.trim).flatMap(_.fold(IO.raiseError(HttpError.NotFound(s"未找到游戏：${gameId.trim}")))(IO.pure))

  private def stateOrInitial(connection: Connection, gameId: String): IO[ClinicWorldState] =
    WorldStateTable.find(connection, gameId).flatMap {
      case Some(value) => IO.pure(value)
      case None =>
        // LoadClinicWorld is a read-only API. Persist only on an explicit write.
        IO.pure(ClinicWorldState.initial(Instant.now().toString))
    }

  private def sameLayout(left: ClinicWorldState, right: ClinicWorldState): Boolean =
    left.tiles.toSet == right.tiles.toSet && left.history == right.history

  private def canAdd(tiles: Set[WorldCell], cell: WorldCell): Boolean =
    cell.x >= minimumX && cell.x < maximumXExclusive && cell.z >= minimumZ && cell.z < maximumZExclusive &&
      !tiles.contains(cell) && List(WorldCell(cell.x - 1, cell.z), WorldCell(cell.x + 1, cell.z), WorldCell(cell.x, cell.z - 1), WorldCell(cell.x, cell.z + 1)).exists(tiles.contains)

  private def normalize(state: ClinicWorldState): IO[ClinicWorldState] =
    if state.furniture.map(_.id).distinct.size != state.furniture.size || state.furniture.exists(item => FurnitureRules.spec(item).isEmpty || !item.x.isFinite || !item.z.isFinite || item.turn < 0 || item.turn > 3 || (!item.stored && !FurnitureRules.legal(item, state))) then IO.raiseError(HttpError.BadRequest("家具数据不合法。"))
    else if state.patients.count(_.stage == "seated") > 1 || state.patients.count(_.stage == "queue") > 5 || state.patients.exists(item => !allowedStages.contains(item.stage)) then
      IO.raiseError(HttpError.BadRequest("患者队列数据不合法。"))
    else IO.pure(state.copy(savedAt = Instant.now().toString))
