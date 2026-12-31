package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class CycleVenue(marks: Vector[VenueMark], bounds: VenueBounds, tolerance: Double, motion: MotionLimits)

object CycleVenue:
  given Encoder[CycleVenue] = deriveEncoder[CycleVenue]
  given Decoder[CycleVenue] = deriveDecoder[CycleVenue]
