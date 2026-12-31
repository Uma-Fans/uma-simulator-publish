package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.RunnerId

final case class TrainingReport(
    mode: TrainingMode,
    score: Double,
    partners: Vector[RunnerId],
    splits: Option[Vector[TrainingSplit]]
) derives services.system.objects.Wire.Format

object TrainingReport:
  given Encoder[TrainingReport] = deriveEncoder[TrainingReport]
  given Decoder[TrainingReport] = deriveDecoder[TrainingReport]
