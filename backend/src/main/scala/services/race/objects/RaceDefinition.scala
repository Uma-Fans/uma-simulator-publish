package services.race.objects

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}
import services.catalog.objects.CareerGoal

/** Immutable part of format 2. Neither checkpoint ticks nor outcomes belong in this value. */
final case class RaceDefinition(setup: RaceSetup, goal: Option[CareerGoal], otherEvents: Vector[RaceResult])

object RaceDefinition:
  given Encoder[RaceDefinition] = deriveEncoder[RaceDefinition]
  given Decoder[RaceDefinition] = deriveDecoder[RaceDefinition]
