package services.consultation

import cats.effect.IO
import cats.syntax.all.*
import io.circe.syntax.*
import munit.CatsEffectSuite
import services.consultation.objects.*
import services.patient.objects.*
import services.consultation.tables.*
import services.consultation.utils.ConsultationSettlement
import services.game.api.StartGameAPIMessage
import services.game.tables.GameStateTable
import services.patient.tables.PatientTable
import services.pharmacy.tables.{DiseaseTable, InventoryTable}
import services.system.database.{DatabaseSchemaInitializer, DatabaseSession, JdbcSupport}

final class ConsultationRefactorSuite extends CatsEffectSuite:
  test("谈话 JSON 只含内容快照，不包含流程、病例或结算字段") {
    val talk = Consultation("talk", "patient", PatientEmotion.Calm, Nil, 3)
    assertEquals(talk.asJson.asObject.get.keys.toSet, Set("id", "patientId", "emotion", "dialogueHistory", "day"))
    IO.unit
  }

  test("消息可派生计数，零收入结算不重复扣声誉，关闭病例且保持谈话日期") {
    val rollback = new RuntimeException("rollback-refactor-test")
    DatabaseSession.initialize.use { db =>
      db.withTransactionConnection { c =>
        for
          _ <- DatabaseSchemaInitializer.initialize(c)
          columns <- JdbcSupport.query(c, "select column_name from information_schema.columns where table_schema = 'public' and table_name = 'consultations'")(_ => ())(_.getString(1))
          _ = assertEquals(columns.toSet, Set("id", "patient_id", "emotion", "day"))
          game <- StartGameAPIMessage("重构事务验证").plan(c)
          patients <- PatientTable.findByGameId(c, game.id)
          disease <- DiseaseTable.findById(c, "disease-common-cold").map(_.get)
          patient = patients.head
          patientCase = PatientCase("refactor-case-" + game.id, patient.id, disease, Nil, CaseStatus.Active)
          _ <- PatientCaseTable.create(c, game.id, patientCase)
          talk = Consultation("refactor-talk-" + game.id, patient.id, PatientEmotion.Calm, Nil, 1)
          visit = PatientVisit(talk, patientCase.id, VisitState.Completed)
          _ <- ConsultationTable.create(c, game.id, visit)
          // 启动时不会有未提交的外键事件；先校验，模拟已有存档上重新初始化。
          _ <- JdbcSupport.execute(c, "set constraints all immediate")
          _ <- ConsultationTableInitializer.initialize(c)
          _ <- JdbcSupport.execute(c, "set constraints all deferred")
          _ <- DialogueMessageTable.append(c, talk.id, DialogueMessage("player", "下一位", "2026-11-27T00:00:00Z"))
          loaded <- ConsultationTable.findById(c, talk.id).map(_.get)
          _ = assertEquals(loaded.dialogueCount, 1)
          _ = assertEquals(loaded.consultation.day, 1)
          _ = assertEquals(loaded.caseId, patientCase.id)
          _ <- ConsultationSettlement.settleIfNeeded(c, talk.id)
          once <- GameStateTable.findById(c, game.id).map(_.get)
          _ <- ConsultationSettlement.settleIfNeeded(c, talk.id)
          twice <- GameStateTable.findById(c, game.id).map(_.get)
          result <- ConsultationTable.findById(c, talk.id).map(_.get)
          closedCase <- PatientCaseTable.findById(c, patientCase.id).map(_.get)
          _ = assertEquals(once.cash, twice.cash)
          _ = assertEquals(once.reputationScore, twice.reputationScore)
          _ = assert(result.outcome.nonEmpty)
          _ = assertEquals(result.outcome.get.cashChange, BigDecimal(0))
          _ = assertEquals(result.consultation.day, 1)
          _ = assertEquals(closedCase.status, CaseStatus.Completed)
          matched = result.copy(outcome = result.outcome.map(_.copy(treatmentEvaluation = Some(TreatmentEvaluation(true, 0.0, "回访查询验证")))))
          _ <- ConsultationTable.update(c, matched)
          eligible <- ConsultationTable.findEligibleForFollowUp(c, game.id, 1, 2)
          _ = assertEquals(eligible.map(_.id), List(talk.id))
          _ <- ConsultationTable.markFollowUpCompleted(c, talk.id)
          _ <- GameStateTable.update(c, twice.copy(currentDay = 2))
          _ <- ConsultationTable.markFollowUpCompleted(c, talk.id)
          followed <- ConsultationTable.findById(c, talk.id).map(_.get)
          _ = assertEquals(followed.followUp, Some(FollowUpRecord(1)))
          ineligible <- ConsultationTable.findEligibleForFollowUp(c, game.id, 1, 3)
          _ = assertEquals(ineligible, Nil)
          _ <- ConsultationTable.update(c, followed.copy(followUp = Some(FollowUpRecord(2))))
          updated <- ConsultationTable.findById(c, talk.id).map(_.get)
          _ = assertEquals(updated.followUp, Some(FollowUpRecord(2)))
          _ = assertEquals(updated.consultation.day, 1)
          copied = updated.copy(consultation = updated.consultation.copy(id = talk.id + "-copy", dialogueHistory = Nil))
          _ <- ConsultationTable.create(c, game.id, copied)
          restoredCopy <- ConsultationTable.findById(c, copied.id).map(_.get)
          _ = assertEquals(restoredCopy.followUp, copied.followUp)
          _ <- GameStateTable.delete(c, game.id)
          _ <- JdbcSupport.execute(c, "set constraints all immediate")
          remaining <- List("patient_visits", "consultation_outcomes", "follow_up_records", "dialogue_messages").traverse { table =>
            JdbcSupport.queryOne(c, s"select count(*) from $table where consultation_id in (?, ?)") { s =>
              s.setString(1, talk.id)
              s.setString(2, copied.id)
            }(_.getLong(1))
          }
          _ = assert(remaining.forall(_.contains(0L)))
          deleted <- ConsultationTable.findById(c, talk.id)
          _ = assertEquals(deleted, None)
          _ <- IO.raiseError[Unit](rollback)
        yield ()
      }.attempt.flatMap {
        case Left(error) if error eq rollback => IO.unit
        case Left(error) => IO.raiseError(error)
        case Right(_) => IO.raiseError(new RuntimeException("Expected rollback"))
      }
    }
  }
