package services.career.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class CareerSummary(
    careerId: CareerId,
    profileId: ProfileId,
    turn: Int,
    status: CareerStatus,
    revision: Int
) derives services.system.objects.Wire.Format

object CareerSummary:
  given Encoder[CareerSummary] = deriveEncoder[CareerSummary]
  given Decoder[CareerSummary] = deriveDecoder[CareerSummary]
