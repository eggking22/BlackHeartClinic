package services.game

import munit.FunSuite
import services.game.utils.GameStateOperations

import java.time.Instant

class GameStateOperationsSuite extends FunSuite:
  test("新游戏初始现金为 1000 元") {
    val state = GameStateOperations.initialState("初始现金测试", Instant.now())
    assertEquals(state.finance.cash, BigDecimal(1000))
  }
