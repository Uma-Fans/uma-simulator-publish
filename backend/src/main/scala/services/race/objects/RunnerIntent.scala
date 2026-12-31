package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class RunnerIntent(
    pace: Double,
    steering: Double,
    effort: Double
)

object RunnerIntent:
  given Encoder[RunnerIntent] = deriveEncoder[RunnerIntent]
  given Decoder[RunnerIntent] = deriveDecoder[RunnerIntent]
