package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class Spurt(
    at: Double,
    speed: Double,
    level: Int
)

object Spurt:
  given Encoder[Spurt] = deriveEncoder[Spurt]
  given Decoder[Spurt] = deriveDecoder[Spurt]
