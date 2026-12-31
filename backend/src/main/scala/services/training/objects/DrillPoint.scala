package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class DrillPoint(
    elapsedMs: Int,
    x: Double,
    y: Double,
    z: Double
) derives services.system.objects.Wire.Format

object DrillPoint:
  given Encoder[DrillPoint] = deriveEncoder[DrillPoint]
  given Decoder[DrillPoint] = deriveDecoder[DrillPoint]
