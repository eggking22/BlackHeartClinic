package services.world.objects

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec

final case class WorldPurchaseResult(cash: BigDecimal, cost: BigDecimal, world: ClinicWorldState)
object WorldPurchaseResult:
  given Codec.AsObject[WorldPurchaseResult] = deriveCodec

final case class WorldClockState(day: Int, minute: Int)
object WorldClockState:
  given Codec.AsObject[WorldClockState] = deriveCodec

final case class FurnitureProduct(id: String, label: String, width: Double, depth: Double, decoration: Double, reputation: Double, price: Int)
object FurnitureProduct:
  given Codec.AsObject[FurnitureProduct] = deriveCodec
