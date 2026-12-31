package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class TrackInterval(
    start: Int,
    end: Int
)

object TrackInterval:
  given Encoder[TrackInterval] = deriveEncoder[TrackInterval]
  given Decoder[TrackInterval] = deriveDecoder[TrackInterval]
