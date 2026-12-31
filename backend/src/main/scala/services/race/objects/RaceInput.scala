package services.race.objects

import io.circe.{Decoder, Encoder}
import services.system.objects.Wire
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class RaceInput(
    sequence: Int,
    pace: Double,
    steering: Double,
    effort: Double
)

object RaceInput:
  given Wire.Format[RaceInput] = Wire.Format.bounded(Wire.Format.derived[RaceInput],RaceLimits.Controls)
  given Encoder[RaceInput] = deriveEncoder[RaceInput]
  given Decoder[RaceInput] = deriveDecoder[RaceInput]
