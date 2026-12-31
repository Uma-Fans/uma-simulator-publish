package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class RaceState(
    tick: Int,
    accepted: Int,
    control: RunnerIntent,
    field: Vector[Motion],
    manualMovement: Boolean = false
)

object RaceState:
  given Encoder[RaceState] = deriveEncoder[RaceState]
  given Decoder[RaceState] = deriveDecoder[RaceState]
