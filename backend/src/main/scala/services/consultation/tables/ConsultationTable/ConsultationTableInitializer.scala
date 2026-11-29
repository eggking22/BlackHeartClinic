package services.consultation.tables

import cats.effect.IO
import services.system.database.JdbcSupport
import java.sql.Connection

object ConsultationTableInitializer:
  // 只创建新结构，不在游戏启动时清空存档。旧结构需显式执行一次性重置迁移。
  private val createSql =
    """
      |do $$ begin
      |  if exists (select 1 from information_schema.columns
      |    where table_schema = 'public' and table_name = 'consultations' and column_name = 'settled') then
      |    raise exception 'Legacy consultation schema: explicit reset migration required';
      |  end if;
      |end $$;
      |create table if not exists consultations (
      |  id varchar(80) primary key,
      |  patient_id varchar(80) not null references patients(id) on delete cascade,
      |  emotion varchar(30) not null,
      |  day integer not null check (day >= 1)
      |);
      |create index if not exists idx_consultations_patient_id on consultations(patient_id);
      |create table if not exists patient_visits (
      |  consultation_id varchar(80) primary key references consultations(id) on delete cascade,
      |  case_id varchar(80) not null references patient_cases(id) deferrable initially deferred,
      |  state varchar(30) not null check (state in ('Waiting', 'InProgress', 'Completed', 'Referred', 'Abandoned'))
      |);
      |do $$ begin
      |  if exists (select 1 from pg_constraint where conrelid = 'patient_visits'::regclass
      |    and conname = 'patient_visits_case_id_fkey' and not condeferrable) then
      |    alter table patient_visits alter constraint patient_visits_case_id_fkey deferrable initially deferred;
      |  end if;
      |end $$;
      |create index if not exists idx_patient_visits_case_id on patient_visits(case_id);
      |create table if not exists consultation_outcomes (
      |  consultation_id varchar(80) primary key references patient_visits(consultation_id) on delete cascade,
      |  day integer not null check (day >= 1),
      |  cash_change numeric(14, 2) not null,
      |  reputation_change double precision not null,
      |  treatment_matched boolean,
      |  treatment_reputation_delta double precision,
      |  treatment_reason varchar(255)
      |);
      |create index if not exists idx_consultation_outcomes_day on consultation_outcomes(day);
      |create table if not exists follow_up_records (
      |  consultation_id varchar(80) primary key references consultation_outcomes(consultation_id) on delete cascade,
      |  day integer not null check (day >= 1)
      |);
      |""".stripMargin

  def initialize(connection: Connection): IO[Unit] = JdbcSupport.execute(connection, createSql)
