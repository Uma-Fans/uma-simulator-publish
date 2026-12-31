package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class RaceConditions(
    surface: Surface,
    phase: Phase,
    corner: Int,
    slope: Double,
    section: Int
)

object RaceConditions:
  given Encoder[RaceConditions] = deriveEncoder[RaceConditions]
  given Decoder[RaceConditions] = deriveDecoder[RaceConditions]
