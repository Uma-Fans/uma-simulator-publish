package services.race.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.race.objects.*

final case class ReviewList(
    attempts: Vector[RaceReview]
) derives services.system.objects.Wire.Format

object ReviewList:
  given Encoder[ReviewList] = deriveEncoder[ReviewList]
  given Decoder[ReviewList] = deriveDecoder[ReviewList]
