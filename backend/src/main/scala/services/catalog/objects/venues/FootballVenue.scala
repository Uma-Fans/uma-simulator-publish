package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class FootballVenue(entrance: VenueMark, goal: VenueMark, ball: VenueMark, spots: Vector[VenueMark],
    zones: Vector[Double], halfWidth: Double, height: Double, startTolerance: Double,
    endTolerance: Double, motion: MotionLimits)

object FootballVenue:
  given Encoder[FootballVenue] = deriveEncoder[FootballVenue]
  given Decoder[FootballVenue] = deriveDecoder[FootballVenue]
