// 3D 诊所世界的持久化数据。经营数值仍由 GameState 管理，
// 此对象只保存空间布局、玩家和可视化队列，避免把场景状态混入经济模型。
package services.world.objects

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class WorldCell(x: Int, z: Int)
object WorldCell:
  given Codec.AsObject[WorldCell] = deriveCodec

final case class WorldVector3(x: Double, y: Double, z: Double, yaw: Double = 0, pitch: Double = 0)
object WorldVector3:
  given Codec.AsObject[WorldVector3] = deriveCodec

final case class WorldFurniture(id: String, x: Double, z: Double, turn: Int, stored: Boolean = false)
object WorldFurniture:
  private val derived: Codec.AsObject[WorldFurniture] = deriveCodec
  given Codec.AsObject[WorldFurniture] = Codec.AsObject.from(
    io.circe.Decoder.instance(c => derived.tryDecode(c.withFocus(j => j.mapObject(o => if o.contains("stored") then o else o.add("stored", io.circe.Json.False))))), derived)

final case class WorldPatient(id: String, name: String, stage: String)
object WorldPatient:
  given Codec.AsObject[WorldPatient] = deriveCodec

final case class ClinicWorldState(
    tiles: List[WorldCell],
    history: List[WorldCell],
    furniture: List[WorldFurniture],
    player: WorldVector3,
    doorOpen: Boolean,
    businessOpen: Boolean,
    patients: List[WorldPatient],
    savedAt: String
)

object ClinicWorldState:
  given Codec.AsObject[ClinicWorldState] = deriveCodec

  val initialTiles: List[WorldCell] =
    (for x <- -3 until 3; z <- 0 until 4 yield WorldCell(x, z)).toList

  def initial(now: String): ClinicWorldState =
    ClinicWorldState(initialTiles, Nil, Nil, WorldVector3(1.5, 0.04, 2.75), false, false, Nil, now)
