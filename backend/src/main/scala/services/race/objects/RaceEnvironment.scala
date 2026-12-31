package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.{CatalogVersion, CoursePathVersion}

/** Narrow projection of frozen race parameters for storage validation and presentation. */
final case class RaceEnvironment(
    weather: Weather,
    season: RaceSeason,
    version: CatalogVersion,
    pathVersion: CoursePathVersion,
    physics: PhysicsRevision
)

object RaceEnvironment:
  given Encoder[RaceEnvironment] = deriveEncoder[RaceEnvironment]
  given Decoder[RaceEnvironment] = deriveDecoder[RaceEnvironment]
