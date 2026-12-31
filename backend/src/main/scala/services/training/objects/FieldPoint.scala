package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class FieldPoint(
    x: Double,
    z: Double
) derives services.system.objects.Wire.Format

object FieldPoint:
  given Encoder[FieldPoint] = deriveEncoder[FieldPoint]
  given Decoder[FieldPoint] = deriveDecoder[FieldPoint]
