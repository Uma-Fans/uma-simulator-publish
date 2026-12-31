package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class Slope(
    start: Int,
    end: Int,
    slope: Int
)

object Slope:
  given Encoder[Slope] = deriveEncoder[Slope]
  given Decoder[Slope] = deriveDecoder[Slope]
