package services.training.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*
import services.career.objects.*
import services.training.objects.*

final case class BeginTrainingRequest(
    careerId: CareerId,
    expectedRevision: Int,
    requestId: RequestId,
    activity: ActivityKind,
    facility: String,
    mode: TrainingMode,
    partners: Vector[RunnerId],
    expectedLayoutVersion: Option[Int] = None
) derives services.system.objects.Wire.Format

object BeginTrainingRequest:
  given Encoder[BeginTrainingRequest] = deriveEncoder[BeginTrainingRequest]
  given Decoder[BeginTrainingRequest] = deriveDecoder[BeginTrainingRequest]
