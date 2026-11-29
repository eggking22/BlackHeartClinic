// 接诊聚合的存取：谈话、流程、结算与回访各有独立的物理表。
package services.consultation.tables

import cats.effect.IO
import cats.syntax.all.*
import services.consultation.objects.{Consultation, TreatmentEvaluation}
import services.patient.objects.{ConsultationOutcome, FollowUpRecord, PatientEmotion, PatientVisit, VisitState}
import services.system.database.JdbcSupport
import java.sql.{Connection, Types}

object ConsultationTable:
  // gameId 只用于确认患者属于本局；游戏归属通过 patients 查询，不重复存储。
  def create(connection: Connection, gameId: String, visit: PatientVisit): IO[Unit] =
    for
      _ <- JdbcSupport.updateExactlyOne(connection,
        """insert into consultations (id, patient_id, emotion, day)
          |select ?, p.id, ?, ? from patients p where p.id = ? and p.game_id = ?""".stripMargin,
        s"未找到本局患者：${visit.patientId}") { s =>
        s.setString(1, visit.id)
        s.setString(2, visit.emotion.toString)
        s.setInt(3, visit.consultation.day)
        s.setString(4, visit.patientId)
        s.setString(5, gameId)
      }
      _ <- JdbcSupport.update(connection,
        "insert into patient_visits (consultation_id, case_id, state) values (?, ?, ?)") { s =>
        s.setString(1, visit.id)
        s.setString(2, visit.caseId)
        s.setString(3, visit.state.toString)
      }
      _ <- saveDetails(connection, visit)
    yield ()

  def findById(connection: Connection, consultationId: String): IO[Option[PatientVisit]] =
    baseQuery(connection, "where c.id = ?")(_.setString(1, consultationId))
      .flatMap(_.headOption.traverse(enrichWithDialogue(connection)))

  def findGameIdById(connection: Connection, consultationId: String): IO[Option[String]] =
    JdbcSupport.queryOne(connection,
      "select p.game_id from consultations c join patients p on p.id = c.patient_id where c.id = ?"
    )(_.setString(1, consultationId))(_.getString("game_id"))

  def findByGameId(connection: Connection, gameId: String): IO[List[PatientVisit]] =
    baseQuery(connection, "where p.game_id = ? order by c.id")(_.setString(1, gameId))
      .flatMap(_.traverse(enrichWithDialogue(connection)))

  def findEligibleForFollowUp(connection: Connection, gameId: String, earliestDay: Int, currentDay: Int): IO[List[PatientVisit]] =
    baseQuery(connection,
      """where p.game_id = ? and o.treatment_matched = true and f.consultation_id is null
        |and o.day >= ? and o.day < ? order by o.day, c.id""".stripMargin) { s =>
      s.setString(1, gameId)
      s.setInt(2, earliestDay)
      s.setInt(3, currentDay)
    }.flatMap(_.traverse(enrichWithDialogue(connection)))

  def markFollowUpCompleted(connection: Connection, consultationId: String): IO[Unit] =
    JdbcSupport.updateExactlyOne(connection,
      """insert into follow_up_records (consultation_id, day)
        |select o.consultation_id, g.current_day from consultation_outcomes o
        |join consultations c on c.id = o.consultation_id
        |join patients p on p.id = c.patient_id join game_sessions g on g.id = p.game_id
        |where c.id = ?
        |on conflict (consultation_id) do update set day = follow_up_records.day""".stripMargin,
      s"未找到已结算接诊：$consultationId")(_.setString(1, consultationId))

  def update(connection: Connection, visit: PatientVisit): IO[Unit] =
    for
      _ <- JdbcSupport.updateExactlyOne(connection,
        "update consultations set emotion = ? where id = ?",
        s"未找到谈话记录：${visit.id}") { s =>
        s.setString(1, visit.emotion.toString)
        s.setString(2, visit.id)
      }
      _ <- JdbcSupport.updateExactlyOne(connection,
        "update patient_visits set case_id = ?, state = ? where consultation_id = ?",
        s"未找到接诊记录：${visit.id}") { s =>
        s.setString(1, visit.caseId)
        s.setString(2, visit.state.toString)
        s.setString(3, visit.id)
      }
      _ <- saveDetails(connection, visit)
    yield ()

  private def saveDetails(connection: Connection, visit: PatientVisit): IO[Unit] =
    val outcomeWrite = visit.outcome match
      case None => JdbcSupport.update(connection,
        "delete from consultation_outcomes where consultation_id = ?")(_.setString(1, visit.id)).void
      case Some(outcome) => JdbcSupport.update(connection,
        """insert into consultation_outcomes
          |(consultation_id, day, cash_change, reputation_change, treatment_matched, treatment_reputation_delta, treatment_reason)
          |values (?, ?, ?, ?, ?, ?, ?)
          |on conflict (consultation_id) do update set day = excluded.day,
          |cash_change = excluded.cash_change, reputation_change = excluded.reputation_change,
          |treatment_matched = excluded.treatment_matched,
          |treatment_reputation_delta = excluded.treatment_reputation_delta, treatment_reason = excluded.treatment_reason""".stripMargin) { s =>
        s.setString(1, visit.id)
        s.setInt(2, outcome.day)
        s.setBigDecimal(3, outcome.cashChange.bigDecimal)
        s.setDouble(4, outcome.reputationChange)
        bindTreatment(s, outcome.treatmentEvaluation, 5)
      }.void
    val followUpWrite = visit.followUp match
      case None => JdbcSupport.update(connection,
        "delete from follow_up_records where consultation_id = ?")(_.setString(1, visit.id)).void
      case Some(record) => JdbcSupport.update(connection,
        """insert into follow_up_records (consultation_id, day) values (?, ?)
          |on conflict (consultation_id) do update set day = excluded.day""".stripMargin) { s =>
        s.setString(1, visit.id)
        s.setInt(2, record.day)
      }.void
    outcomeWrite *> followUpWrite

  def delete(connection: Connection, consultationId: String): IO[Unit] =
    JdbcSupport.deleteExactlyOne(connection, "delete from consultations where id = ?",
      s"未找到谈话记录：$consultationId")(_.setString(1, consultationId))

  private val selectSql =
    """select c.id, c.patient_id, c.emotion, c.day, v.case_id, v.state,
      |o.consultation_id as outcome_id, o.day as outcome_day, o.cash_change, o.reputation_change,
      |o.treatment_matched, o.treatment_reputation_delta, o.treatment_reason, f.day as follow_up_day
      |from consultations c
      |join patients p on p.id = c.patient_id
      |join patient_visits v on v.consultation_id = c.id
      |left join consultation_outcomes o on o.consultation_id = c.id
      |left join follow_up_records f on f.consultation_id = c.id
      |""".stripMargin

  private def baseQuery(connection: Connection, suffix: String)(bind: java.sql.PreparedStatement => Unit): IO[List[PatientVisit]] =
    JdbcSupport.query(connection, selectSql + suffix)(bind)(readVisit)

  private def enrichWithDialogue(connection: Connection)(visit: PatientVisit): IO[PatientVisit] =
    DialogueMessageTable.findByConsultationId(connection, visit.id).map(messages =>
      visit.copy(consultation = visit.consultation.copy(dialogueHistory = messages)))

  private def readVisit(r: java.sql.ResultSet): PatientVisit =
    PatientVisit(
      consultation = Consultation(
        id = r.getString("id"), patientId = r.getString("patient_id"),
        emotion = PatientEmotion.fromString(r.getString("emotion")).fold(message => throw new IllegalStateException(message), identity),
        dialogueHistory = Nil, day = r.getInt("day")
      ),
      caseId = r.getString("case_id"),
      state = VisitState.fromString(r.getString("state")).fold(message => throw new IllegalStateException(message), identity),
      outcome = Option(r.getString("outcome_id")).map(_ => ConsultationOutcome(
        r.getInt("outcome_day"), BigDecimal(r.getBigDecimal("cash_change")), r.getDouble("reputation_change"), readTreatment(r))),
      followUp = Option(r.getObject("follow_up_day")).map(_ => FollowUpRecord(r.getInt("follow_up_day")))
    )

  private def readTreatment(r: java.sql.ResultSet): Option[TreatmentEvaluation] =
    Option(r.getObject("treatment_matched")).map(_ => TreatmentEvaluation(
      r.getBoolean("treatment_matched"), r.getDouble("treatment_reputation_delta"),
      Option(r.getString("treatment_reason")).getOrElse("")))

  private def bindTreatment(s: java.sql.PreparedStatement, treatment: Option[TreatmentEvaluation], start: Int): Unit =
    treatment match
      case Some(value) =>
        s.setBoolean(start, value.matched)
        s.setDouble(start + 1, value.reputationDelta)
        s.setString(start + 2, value.reason)
      case None =>
        s.setNull(start, Types.BOOLEAN)
        s.setNull(start + 1, Types.DOUBLE)
        s.setNull(start + 2, Types.VARCHAR)
