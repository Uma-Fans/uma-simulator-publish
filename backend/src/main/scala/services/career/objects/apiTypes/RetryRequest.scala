package services.career.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*
import services.race.objects.*
import services.career.objects.*

final case class RetryRequest(
    careerId: CareerId,
    expectedRevision: Int,
    requestId: RequestId,
    attemptId: AttemptId,
    style: Style
) derives services.system.objects.Wire.Format

object RetryRequest:
  given Encoder[RetryRequest] = deriveEncoder[RetryRequest]
  given Decoder[RetryRequest] = deriveDecoder[RetryRequest]
