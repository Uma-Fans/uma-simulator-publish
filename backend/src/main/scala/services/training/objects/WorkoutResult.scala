package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class WorkoutResult(
    session: TrainingSession,
    report: TrainingReport
)

object WorkoutResult:
  given Encoder[WorkoutResult] = deriveEncoder[WorkoutResult]
  given Decoder[WorkoutResult] = deriveDecoder[WorkoutResult]
