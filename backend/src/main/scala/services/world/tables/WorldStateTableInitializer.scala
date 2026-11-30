package services.world.tables

import cats.effect.IO
import services.system.database.JdbcSupport

import java.sql.Connection

object WorldStateTableInitializer:
  private val createSql =
    """
      |create table if not exists clinic_world_states (
      |  game_id varchar(80) primary key references game_sessions(id) on delete cascade,
      |  state_json text not null,
      |  updated_at timestamptz not null default now()
      |);
      |""".stripMargin

  def initialize(connection: Connection): IO[Unit] = JdbcSupport.execute(connection, createSql)
