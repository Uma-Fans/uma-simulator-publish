package services.training.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*
import services.career.objects.*
import services.training.objects.*

final case class TrainingSessionView(
    id: TrainingId,
    mode: TrainingMode,
    activity: ActivityKind,
    participants: Vector[RunnerId],
    risk: Int,
    targets: Vector[DrillTarget],
    progress: Int,
    grades: Vector[Double],
    solutions: Vector[String],
    revision: Int,
    layoutVersion: Int
) derives services.system.objects.Wire.Format

object TrainingSessionView:
  given Encoder[TrainingSessionView] = deriveEncoder[TrainingSessionView]
  given Decoder[TrainingSessionView] = deriveDecoder[TrainingSessionView]
