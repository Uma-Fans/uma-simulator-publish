package services.training.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*
import services.training.objects.*

final case class CheckpointRequest(
    careerId: CareerId,
    expectedRevision: Int,
    requestId: RequestId,
    sessionId: TrainingId,
    index: Int,
    sample: DrillSample
) derives services.system.objects.Wire.Format

object CheckpointRequest:
  given Encoder[CheckpointRequest] = deriveEncoder[CheckpointRequest]
  given Decoder[CheckpointRequest] = deriveDecoder[CheckpointRequest]
