package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class SurfaceChange(
    start: Int,
    surface: Surface
)

object SurfaceChange:
  given Encoder[SurfaceChange] = deriveEncoder[SurfaceChange]
  given Decoder[SurfaceChange] = deriveDecoder[SurfaceChange]
