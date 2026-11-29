// game_sessions 表初始化：主表先于所有带 game_id 外键的业务表创建。
package services.game.tables

import cats.effect.IO
import services.system.database.JdbcSupport

import java.sql.Connection

object GameStateTableInitializer:
  private val createSql =
    """
      |create table if not exists game_sessions (
      |  id varchar(80) primary key,
      |  player_name varchar(120) not null,
      |  current_day integer not null,
      |  current_minute integer not null default 510 check (current_minute between 0 and 1440),
      |  cash numeric(14, 2) not null,
      |  reputation double precision not null,
      |  day_starting_reputation double precision not null,
      |  bankrupt boolean not null default false,
      |  created_at timestamptz not null,
      |  updated_at timestamptz not null
      |);
      |alter table game_sessions add column if not exists current_minute integer;
      |update game_sessions set current_minute = 510 where current_minute is null;
      |alter table game_sessions alter column current_minute set not null;
      |alter table game_sessions add column if not exists day_starting_reputation double precision;
      |update game_sessions set day_starting_reputation = reputation where day_starting_reputation is null;
      |alter table game_sessions alter column day_starting_reputation set not null;
      |""".stripMargin

  def initialize(connection: Connection): IO[Unit] =
    JdbcSupport.execute(connection, createSql)
