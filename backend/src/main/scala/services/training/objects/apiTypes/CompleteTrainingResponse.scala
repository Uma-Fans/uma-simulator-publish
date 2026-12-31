package services.training.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*
import services.training.objects.*

final case class CompleteTrainingResponse(
    result: TurnResult,
    revision: Int,
    score: Double
) derives services.system.objects.Wire.Format

object CompleteTrainingResponse:
  given Encoder[CompleteTrainingResponse] = deriveEncoder[CompleteTrainingResponse]
  given Decoder[CompleteTrainingResponse] = deriveDecoder[CompleteTrainingResponse]
