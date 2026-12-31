package services.race.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*
import services.race.objects.*

final case class AcceptLossRequest(
    careerId: CareerId,
    expectedRevision: Int,
    requestId: RequestId,
    attemptId: AttemptId
) derives services.system.objects.Wire.Format

object AcceptLossRequest:
  given Encoder[AcceptLossRequest] = deriveEncoder[AcceptLossRequest]
  given Decoder[AcceptLossRequest] = deriveDecoder[AcceptLossRequest]
