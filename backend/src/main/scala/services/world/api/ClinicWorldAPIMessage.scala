package services.world.api

import cats.effect.IO
import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.system.api.APIMessage
import services.world.objects.*
import services.world.utils.ClinicWorldOperations

import java.sql.Connection

final case class LoadClinicWorldAPIMessage(gameId: String) extends APIMessage[ClinicWorldState]:
  def plan(connection: Connection): IO[ClinicWorldState] = ClinicWorldOperations.load(connection, gameId)
object LoadClinicWorldAPIMessage:
  given Codec.AsObject[LoadClinicWorldAPIMessage] = deriveCodec

final case class SaveClinicWorldAPIMessage(gameId: String, world: ClinicWorldState) extends APIMessage[ClinicWorldState]:
  def plan(connection: Connection): IO[ClinicWorldState] = ClinicWorldOperations.save(connection, gameId, world)
object SaveClinicWorldAPIMessage:
  given Codec.AsObject[SaveClinicWorldAPIMessage] = deriveCodec

final case class PurchaseExpansionAPIMessage(gameId: String, cell: WorldCell) extends APIMessage[WorldPurchaseResult]:
  def plan(connection: Connection): IO[WorldPurchaseResult] = ClinicWorldOperations.purchase(connection, gameId, cell)
object PurchaseExpansionAPIMessage:
  given Codec.AsObject[PurchaseExpansionAPIMessage] = deriveCodec

final case class UndoExpansionAPIMessage(gameId: String) extends APIMessage[WorldPurchaseResult]:
  def plan(connection: Connection): IO[WorldPurchaseResult] = ClinicWorldOperations.undo(connection, gameId)
object UndoExpansionAPIMessage:
  given Codec.AsObject[UndoExpansionAPIMessage] = deriveCodec

final case class AdvanceWorldTimeAPIMessage(gameId: String, minutes: Int) extends APIMessage[WorldClockState]:
  def plan(connection: Connection): IO[WorldClockState] = ClinicWorldOperations.advanceTime(connection, gameId, minutes)
object AdvanceWorldTimeAPIMessage:
  given Codec.AsObject[AdvanceWorldTimeAPIMessage] = deriveCodec

final case class GetFurnitureCatalogAPIMessage() extends APIMessage[List[FurnitureProduct]]:
  def plan(connection: Connection): IO[List[FurnitureProduct]] = IO.pure(services.world.utils.FurnitureRules.products)
object GetFurnitureCatalogAPIMessage:
  given Codec.AsObject[GetFurnitureCatalogAPIMessage] = deriveCodec

final case class PurchaseFurnitureAPIMessage(gameId: String, productId: String, requestId: String) extends APIMessage[WorldPurchaseResult]:
  def plan(connection: Connection): IO[WorldPurchaseResult] = ClinicWorldOperations.purchaseFurniture(connection,gameId,productId,requestId)
object PurchaseFurnitureAPIMessage:
  given Codec.AsObject[PurchaseFurnitureAPIMessage] = deriveCodec
