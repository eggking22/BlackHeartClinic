package services.achievement.tables

import cats.effect.IO
import services.system.database.JdbcSupport

import java.sql.Connection

object AchievementTableInitializer:
  private val createSql =
    """
      |create table if not exists game_achievements (
      |  id varchar(80) primary key,
      |  game_id varchar(80) not null,
      |  achievement_id varchar(80) not null,
      |  unlocked_at timestamptz not null,
      |  constraint uq_game_achievement unique (game_id, achievement_id),
      |  constraint fk_game_achievement_game foreign key (game_id) references game_sessions(id) on delete cascade
      |);
      |create index if not exists idx_game_achievements_game_id on game_achievements(game_id);
      |do $$ begin
      |  if not exists (select 1 from pg_constraint where conname = 'fk_game_achievement_game') then
      |    alter table game_achievements add constraint fk_game_achievement_game foreign key (game_id) references game_sessions(id) on delete cascade;
      |  end if;
      |end $$;
      |""".stripMargin

  def initialize(connection: Connection): IO[Unit] = JdbcSupport.execute(connection, createSql)
