package services.career.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*
import services.career.objects.*

final case class StartCareerRequest(
    profileId: ProfileId,
    requestId: RequestId
) derives services.system.objects.Wire.Format

object StartCareerRequest:
  given Encoder[StartCareerRequest] = deriveEncoder[StartCareerRequest]
  given Decoder[StartCareerRequest] = deriveDecoder[StartCareerRequest]
