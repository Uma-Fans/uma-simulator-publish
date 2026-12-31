package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class PoolVenue(entrance: VenueMark, basin: VenueMark, edge: VenueMark, marks: Vector[VenueMark],
    offsets: Vector[Double], bounds: VenueBounds, tolerance: Double, motion: MotionLimits)

object PoolVenue:
  given Encoder[PoolVenue] = deriveEncoder[PoolVenue]
  given Decoder[PoolVenue] = deriveDecoder[PoolVenue]
