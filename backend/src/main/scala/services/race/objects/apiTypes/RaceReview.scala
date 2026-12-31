package services.race.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.race.objects.*

final case class RaceReview(
    turn: Int,
    status: AttemptStatus,
    result: RaceResult,
    pathVersion: String
) derives services.system.objects.Wire.Format

object RaceReview:
  given Encoder[RaceReview] = deriveEncoder[RaceReview]
  given Decoder[RaceReview] = deriveDecoder[RaceReview]
