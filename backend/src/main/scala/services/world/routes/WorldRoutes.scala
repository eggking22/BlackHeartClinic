package services.world.routes

import services.system.api.{ApiServiceMessages, RegisteredAPIMessage}
import services.world.api.*
import services.world.objects.{ClinicWorldState, WorldClockState, WorldPurchaseResult, FurnitureProduct}

object WorldRoutes:
  val apiMessages: ApiServiceMessages = ApiServiceMessages(
    "world",
    List(
      RegisteredAPIMessage.query[GetFurnitureCatalogAPIMessage, List[FurnitureProduct]],
      RegisteredAPIMessage.api[PurchaseFurnitureAPIMessage, WorldPurchaseResult],
      RegisteredAPIMessage.query[LoadClinicWorldAPIMessage, ClinicWorldState],
      RegisteredAPIMessage.api[SaveClinicWorldAPIMessage, ClinicWorldState],
      RegisteredAPIMessage.api[PurchaseExpansionAPIMessage, WorldPurchaseResult],
      RegisteredAPIMessage.api[UndoExpansionAPIMessage, WorldPurchaseResult],
      RegisteredAPIMessage.api[AdvanceWorldTimeAPIMessage, WorldClockState]
    )
  )
