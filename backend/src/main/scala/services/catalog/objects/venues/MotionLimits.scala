package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class MotionLimits(speed: Double, minY: Double, maxY: Double, step: Double, radius: Double)

object MotionLimits:
  given Encoder[MotionLimits] = deriveEncoder[MotionLimits]
  given Decoder[MotionLimits] = deriveDecoder[MotionLimits]
