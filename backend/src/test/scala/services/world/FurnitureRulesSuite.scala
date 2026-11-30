package services.world
import munit.FunSuite
import services.world.objects.*
import services.world.utils.*
import io.circe.parser.decode
import io.circe.syntax.*
class FurnitureRulesSuite extends FunSuite:
  def state(items: WorldFurniture*) = ClinicWorldState.initial("").copy(tiles = (for x <- -10 until 15; z <- 0 until 15 yield WorldCell(x,z)).toList, furniture = items.toList)
  test("旧家具存档默认已摆放；收纳状态往返") {
    assertEquals(decode[WorldFurniture]("""{"id":"ReadingStand","x":0,"z":2,"turn":0}""").toOption.get.stored,false)
    val f = WorldFurniture("ReadingStand",0,2,0,true)
    assertEquals(decode[WorldFurniture](f.asJson.noSpaces).toOption.get,f)
  }
  test("同类第一件全额第二件一半第三件零；仓库不占次数") {
    val a=WorldFurniture("ReadingStand",0,2,0)
    val b=WorldFurniture("ReadingStand#2",2,2,0)
    val c=WorldFurniture("ReadingStand#3",4,2,0)
    assertEquals(FurnitureRules.calculate(state(a,b,c)),FurnitureBonus(3,.75))
    assertEquals(FurnitureRules.calculate(state(a.copy(stored=true),b,c)),FurnitureBonus(3,.75))
    assertEquals(FurnitureRules.calculate(state(a.copy(stored=true))),FurnitureBonus())
  }
  test("非法位置、重叠、入口不产生收益；旋转交换占地") {
    val a=WorldFurniture("WaitingPair",0,2,1)
    assertEquals(FurnitureRules.dimensions(a),(1.0,1.5))
    assertEquals(FurnitureRules.calculate(state(a,a.copy(id="ReadingStand"))),FurnitureBonus())
    for f <- List(a.copy(x=99),a.copy(x=.1),a.copy(z=0),a.copy(x=Double.NaN)) do
      assertEquals(FurnitureRules.calculate(state(f)),FurnitureBonus())
  }
  test("小费零仍为零、20点加20%、封顶50%，声誉封顶100") {
    assertEquals(FurnitureBonus(20,2).tip(BigDecimal(10)),BigDecimal(12))
    assertEquals(FurnitureBonus(80,2).tip(BigDecimal(10)),BigDecimal(15))
    assertEquals(FurnitureBonus(80,2).tip(BigDecimal(0)),BigDecimal(0))
    assertEquals(FurnitureBonus(20,10).effectiveReputation(98),100.0)
  }
  test("所有家具网格尺寸合法；家具总声誉封顶10") {
    assertEquals(FurnitureRules.catalog.size,12)
    FurnitureRules.catalog.values.foreach { s =>
      assert(s.width*2 == math.rint(s.width*2) && s.depth*2 == math.rint(s.depth*2))
      assert(s.width*s.depth >= 1 && s.width*s.depth <= 10)
    }
    val items=List("HealthReading","GreenLounge","KidsReading","SofaSet").zipWithIndex.flatMap { (id,i) => List(WorldFurniture(id,-9+i*5,3,0),WorldFurniture(id+"#2",-9+i*5,8,0)) }
    assertEquals(FurnitureRules.calculate(state(items*)).reputation,10.0)
  }
