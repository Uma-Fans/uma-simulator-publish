package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class Corner(
    start: Int,
    end: Int,
    number: Int
)

object Corner:
  given Encoder[Corner] = deriveEncoder[Corner]
  given Decoder[Corner] = deriveDecoder[Corner]
