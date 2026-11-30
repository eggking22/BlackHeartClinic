package services.world.utils

import services.world.objects.*
import services.world.tables.WorldStateTable
import cats.effect.IO
import java.sql.Connection
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class FurnitureBonus(decoration: Double = 0, reputation: Double = 0):
  def tipMultiplier: Double = 1 + decoration.min(50) / 100
  def effectiveReputation(base: Double): Double = (base + reputation).min(100)
  def tip(base: BigDecimal): BigDecimal = services.economy.utils.Money.round(base * BigDecimal(tipMultiplier.toString))
object FurnitureBonus:
  given Codec.AsObject[FurnitureBonus] = deriveCodec

object FurnitureRules:
  final case class Spec(width: Double, depth: Double, decoration: Double, reputation: Double)
  val catalog: Map[String, Spec] = Map(
    "TerracottaPlant" -> Spec(1,1,2,0), "ReadingStand" -> Spec(1,1,2,.5),
    "WaitingPair" -> Spec(1.5,1,3,.5), "WaterStation" -> Spec(1,1.5,2,1),
    "WaitingBench" -> Spec(2,1,4,1), "WoodDisplay" -> Spec(2,1,5,0),
    "PlantTrough" -> Spec(2,1.5,7,0), "Aquarium" -> Spec(2,2,9,0),
    "KidsReading" -> Spec(2,2.5,6,2), "SofaSet" -> Spec(3,2,10,1.5),
    "HealthReading" -> Spec(4,2,10,3), "GreenLounge" -> Spec(4,2.5,15,2))
  val legacy = Map("DoctorDesk" -> Spec(2,1,0,0), "DoctorChair" -> Spec(1,1,0,0), "PatientChair" -> Spec(.5,.5,0,0), "MedicineCabinet" -> Spec(1.5,.5,0,0))
  def kind(item: WorldFurniture): String = item.id.takeWhile(_ != '#')
  def spec(item: WorldFurniture): Option[Spec] = (catalog ++ legacy).get(kind(item))
  def dimensions(item: WorldFurniture): (Double, Double) =
    val s = spec(item).get
    if item.turn % 2 == 0 then (s.width, s.depth) else (s.depth, s.width)
  def overlaps(a: WorldFurniture, b: WorldFurniture): Boolean =
    val (w,d) = dimensions(a); val (bw,bd) = dimensions(b)
    a.x < b.x+bw && a.x+w > b.x && a.z < b.z+bd && a.z+d > b.z
  def legal(item: WorldFurniture, state: ClinicWorldState): Boolean =
    if item.stored || spec(item).isEmpty || !item.x.isFinite || !item.z.isFinite || item.turn < 0 || item.turn > 3 || item.x*2 != math.rint(item.x*2) || item.z*2 != math.rint(item.z*2) then false
    else
      val (w,d) = dimensions(item)
      val tiles = state.tiles.toSet
      val inside = (for x <- 0 until (w*2).toInt; z <- 0 until (d*2).toInt yield WorldCell(math.floor(item.x+x*.5+.25).toInt, math.floor(item.z+z*.5+.25).toInt)).forall(tiles.contains)
      val entrance = item.x < 2.9 && item.x+w > .1 && item.z < 1.4 && item.z+d > 0
      inside && !entrance && !state.furniture.exists(other => other.id != item.id && !other.stored && spec(other).nonEmpty && overlaps(item, other))
  def calculate(state: ClinicWorldState): FurnitureBonus =
    val eligible = state.furniture.filter(legal(_,state)).groupBy(kind)
    val values = eligible.toList.map { (id, items) =>
      val s = (catalog ++ legacy)(id)
      val factor = if items.size >= 2 then 1.5 else 1.0
      FurnitureBonus(s.decoration*factor,s.reputation*factor)
    }
    FurnitureBonus(values.map(_.decoration).sum,values.map(_.reputation).sum.min(10))
  def load(connection: Connection, gameId: String): IO[FurnitureBonus] =
    WorldStateTable.find(connection,gameId).map(_.map(calculate).getOrElse(FurnitureBonus()))

  val products: List[FurnitureProduct] = List(
    FurnitureProduct("TerracottaPlant","陶土盆栽",1,1,2,0,100),
    FurnitureProduct("ReadingStand","立式阅读架",1,1,2,0.5,180),
    FurnitureProduct("WaitingPair","双人候诊椅",1.5,1,3,0.5,250),
    FurnitureProduct("WaterStation","饮水台",1,1.5,2,1,350),
    FurnitureProduct("WaitingBench","三人候诊长椅",2,1,4,1,400),
    FurnitureProduct("WoodDisplay","木质展示柜",2,1,5,0,450),
    FurnitureProduct("PlantTrough","大型绿植花槽",2,1.5,7,0,600),
    FurnitureProduct("Aquarium","复古水族柜",2,2,9,0,900),
    FurnitureProduct("KidsReading","儿童阅读角",2,2.5,6,2,1000),
    FurnitureProduct("SofaSet","舒适候诊沙发组",3,2,10,1.5,1200),
    FurnitureProduct("HealthReading","社区健康阅读区",4,2,10,3,1600),
    FurnitureProduct("GreenLounge","室内绿植休息区",4,2.5,15,2,2000)
  )
  def grantTestStock(state: ClinicWorldState): ClinicWorldState =
    state.copy(furniture = state.furniture ++ products.filterNot(p => state.furniture.exists(_.id == p.id)).map(p => WorldFurniture(p.id,0,0,0,true)))
