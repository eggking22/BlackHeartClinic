package services.world
import cats.effect.IO
import munit.CatsEffectSuite
import services.world.objects.*
import services.world.utils.*
import services.game.api.StartGameAPIMessage
import services.game.tables.GameStateTable
import services.economy.tables.LedgerTable
import services.system.database.{DatabaseSchemaInitializer,DatabaseSession}
class FurnitureShopSuite extends CatsEffectSuite:
  test("购买扣款一次、入库无收益、不能伪造所有权、陈旧快照不丢货") {
    val rollback=new RuntimeException("shop-rollback")
    DatabaseSession.initialize.use { db =>
      db.withTransactionConnection { c =>
        for
          _ <- DatabaseSchemaInitializer.initialize(c)
          game <- StartGameAPIMessage("商店事务验收").plan(c)
          initial <- ClinicWorldOperations.load(c,game.id)
          _ = assertEquals(initial.furniture.size,12)
          first <- ClinicWorldOperations.purchaseFurniture(c,game.id,"ReadingStand","test-request-0001")
          again <- ClinicWorldOperations.purchaseFurniture(c,game.id,"ReadingStand","test-request-0001")
          _ = assertEquals(first.cash,BigDecimal(820))
          _ = assertEquals(again.cash,first.cash)
          _ = assertEquals(again.world.furniture.size,13)
          bonus <- FurnitureRules.load(c,game.id)
          _ = assertEquals(bonus,FurnitureBonus())
          stale <- ClinicWorldOperations.save(c,game.id,initial)
          _ = assertEquals(stale.furniture.size,13)
          forged <- ClinicWorldOperations.save(c,game.id,stale.copy(furniture=stale.furniture :+ WorldFurniture("ReadingStand#forged",0,0,0,true))).attempt
          _ = assert(forged.isLeft)
          second <- ClinicWorldOperations.purchaseFurniture(c,game.id,"ReadingStand","test-request-0002")
          readings=second.world.furniture.filter(i => FurnitureRules.kind(i)=="ReadingStand").zipWithIndex.map((i,n) => i.copy(x = -2+n*2,z=2,stored=false))
          placed=second.world.copy(furniture=second.world.furniture.filterNot(i => FurnitureRules.kind(i)=="ReadingStand")++readings)
          _ <- ClinicWorldOperations.save(c,game.id,placed)
          active <- FurnitureRules.load(c,game.id)
          _ = assertEquals(active,FurnitureBonus(3,.75))
          shortage <- ClinicWorldOperations.purchaseFurniture(c,game.id,"Aquarium","test-request-0003").attempt
          _ = assert(shortage.isLeft)
          after <- GameStateTable.findById(c,game.id).map(_.get)
          _ = assertEquals(after.cash,BigDecimal(640))
          ledger <- LedgerTable.findByGameId(c,game.id)
          _ = assertEquals(ledger.count(_.transactionType=="furniture-purchase"),2)
          _ <- IO.raiseError[Unit](rollback)
        yield ()
      }.attempt.flatMap {
        case Left(e) if e eq rollback => IO.unit
        case Left(e) => IO.raiseError(e)
        case _ => IO.raiseError(new RuntimeException("Expected rollback"))
      }
    }
  }
