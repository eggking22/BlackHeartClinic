-- One-time reset explicitly authorized on 2026-11-27. Never run at application startup.
-- Only the migrated E-drive database on port 55432 is allowed.
\set ON_ERROR_STOP on
begin;
do $$ begin
  if current_database() <> 'ai_clinic_simulation'
    or current_setting('port') <> '55432'
    or lower(replace(current_setting('data_directory'), chr(92), '/')) <> 'e:/blackheartclinic/runtime/db' then
    raise exception 'Refusing to reset a database outside E:/BlackHeartClinic/runtime/db';
  end if;
  if not exists (select 1 from information_schema.columns where table_schema = 'public'
    and table_name = 'consultations' and column_name = 'settled') then
    raise exception 'Reset already applied or schema does not match; no saves deleted';
  end if;
end $$;
delete from game_sessions;
alter table consultations
  drop column game_id,
  drop column case_id,
  drop column status,
  drop column dialogue_count,
  drop column cash_change,
  drop column reputation_change,
  drop column settled,
  drop column closed_day,
  drop column follow_up_completed,
  drop column treatment_matched,
  drop column treatment_reputation_delta,
  drop column treatment_reason,
  drop column follow_up_day;
alter table consultations add constraint consultation_day_positive check (day >= 1);
commit;
