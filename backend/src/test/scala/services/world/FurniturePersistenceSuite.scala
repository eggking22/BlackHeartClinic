package services.world
import cats.effect.IO
import munit.CatsEffectSuite
import services.world.objects.*
import services.world.utils.*
import services.game.api.StartGameAPIMessage
import services.game.tables.GameStateTable
import services.patient.tables.PatientTable
import services.patient.objects.*
import services.consultation.objects.*
import services.consultation.tables.*
import services.consultation.utils.ConsultationSettlement
import services.pharmacy.tables.DiseaseTable
import services.economy.tables.LedgerTable
import services.economy.utils.Money
import services.system.database.{DatabaseSchemaInitializer, DatabaseSession}

class FurniturePersistenceSuite extends CatsEffectSuite:
  test("事务回滚测试：家具摆放收纳不写永久声誉；结算使用装饰加成且幂等") {
    val rollback = new RuntimeException("furniture-test-rollback")
    DatabaseSession.initialize.use { db =>
      db.withTransactionConnection { c =>
        for
          _ <- DatabaseSchemaInitializer.initialize(c)
          game <- StartGameAPIMessage("家具事务测试").plan(c)
          world <- ClinicWorldOperations.load(c,game.id)
          placed = world.copy(furniture=world.furniture.map(i => if i.id == "ReadingStand" then i.copy(x=1,z=2,stored=false) else i))
          _ <- ClinicWorldOperations.save(c,game.id,placed)
          bonus <- FurnitureRules.load(c,game.id)
          _ = assertEquals(bonus,FurnitureBonus(2,.5))
          _ <- ClinicWorldOperations.save(c,game.id,placed.copy(furniture=placed.furniture.map(_.copy(stored=true))))
          stored <- FurnitureRules.load(c,game.id)
          _ = assertEquals(stored,FurnitureBonus())
          _ <- ClinicWorldOperations.save(c,game.id,placed)
          before <- GameStateTable.findById(c,game.id).map(_.get)
          _ = assertEquals(before.reputationScore,game.reputation.score)
          rejected <- ClinicWorldOperations.save(c,game.id,placed.copy(furniture=List(WorldFurniture("ReadingStand",100,2,0)))).attempt
          _ = assert(rejected.isLeft)
          patients <- PatientTable.findByGameId(c,game.id)
          disease <- DiseaseTable.findById(c,"disease-common-cold").map(_.get)
          patientCase = PatientCase("furniture-case-"+game.id,patients.head.id,disease,Nil,CaseStatus.Active)
          _ <- PatientCaseTable.create(c,game.id,patientCase)
          talk = Consultation("furniture-talk-"+game.id,patients.head.id,PatientEmotion.Calm,Nil,1)
          _ <- ConsultationTable.create(c,game.id,PatientVisit(talk,patientCase.id,VisitState.Completed))
          _ <- PrescriptionItemTable.addIfMissing(c,talk.id,"medicine-cold")
          _ <- PlayerTextAnalysisTable.append(c,talk.id,PlayerTextAnalysis(PlayerAttitude.Polite,PlayerIntent.Other,Nil,1))
          items <- PrescriptionItemTable.findByConsultationId(c,talk.id)
          expected = bonus.tip(Money.round(items.head.medicine.price.salePrice*BigDecimal(".15")))
          _ <- ConsultationSettlement.settleIfNeeded(c,talk.id)
          _ <- ConsultationSettlement.settleIfNeeded(c,talk.id)
          ledger <- LedgerTable.findByGameId(c,game.id)
          tips = ledger.filter(_.transactionType == "patient-tip")
          _ = assertEquals(tips.size,1)
          _ = assertEquals(tips.head.amount,expected)
          _ <- IO.raiseError[Unit](rollback)
        yield ()
      }.attempt.flatMap {
        case Left(error) if error eq rollback => IO.unit
        case Left(error) => IO.raiseError(error)
        case Right(_) => IO.raiseError(new RuntimeException("Expected rollback"))
      }
    }
  }
