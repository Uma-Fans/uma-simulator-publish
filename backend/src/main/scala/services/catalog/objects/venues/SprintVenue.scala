package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class SprintVenue(entrance: VenueMark, marks: Vector[VenueMark], offsets: Vector[Double],
    hurdles: Vector[String], halfWidth: Double, clearance: Double, startTolerance: Double,
    endTolerance: Double, backstep: Double, lanePadding: Double, motion: MotionLimits)

object SprintVenue:
  given Encoder[SprintVenue] = deriveEncoder[SprintVenue]
  given Decoder[SprintVenue] = deriveDecoder[SprintVenue]
