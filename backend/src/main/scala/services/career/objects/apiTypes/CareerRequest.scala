package services.career.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*

final case class CareerRequest(
    careerId: CareerId
) derives services.system.objects.Wire.Format

object CareerRequest:
  given Encoder[CareerRequest] = deriveEncoder[CareerRequest]
  given Decoder[CareerRequest] = deriveDecoder[CareerRequest]
