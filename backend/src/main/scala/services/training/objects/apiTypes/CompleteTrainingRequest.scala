package services.training.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*
import services.training.objects.*

final case class CompleteTrainingRequest(
    careerId: CareerId,
    expectedRevision: Int,
    requestId: RequestId,
    sessionId: TrainingId,
    samples: Vector[DrillSample]
) derives services.system.objects.Wire.Format

object CompleteTrainingRequest:
  given Encoder[CompleteTrainingRequest] = deriveEncoder[CompleteTrainingRequest]
  given Decoder[CompleteTrainingRequest] = deriveDecoder[CompleteTrainingRequest]
