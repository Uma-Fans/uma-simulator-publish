package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.api.ReadCatalogMessage
import services.race.utils.RaceEngine
import services.system.api.NoRequestMessage

/** Fail a release build or startup before accepting a career with unsupported skill rules. */
final case class ValidateRaceRulesMessage() extends NoRequestMessage[Unit]:
  def plan(connection: Connection): IO[Unit] =
    ReadCatalogMessage().plan(connection).flatMap(data => IO(RaceEngine.programs(data)).void)
