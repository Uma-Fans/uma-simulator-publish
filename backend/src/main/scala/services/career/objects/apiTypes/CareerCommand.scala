package services.career.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*

final case class CareerCommand(
    careerId: CareerId,
    expectedRevision: Int,
    requestId: RequestId
) derives services.system.objects.Wire.Format

object CareerCommand:
  given Encoder[CareerCommand] = deriveEncoder[CareerCommand]
  given Decoder[CareerCommand] = deriveDecoder[CareerCommand]
