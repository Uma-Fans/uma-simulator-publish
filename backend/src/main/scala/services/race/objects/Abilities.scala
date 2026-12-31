package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class Abilities(
    speed: Double,
    stamina: Double,
    power: Double,
    guts: Double,
    wit: Double,
    surface: Grade,
    distance: Grade
)

object Abilities:
  given Encoder[Abilities] = deriveEncoder[Abilities]
  given Decoder[Abilities] = deriveDecoder[Abilities]
