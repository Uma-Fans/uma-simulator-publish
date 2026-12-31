package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*
import services.career.objects.*

final case class TrainingSession(
    id: TrainingId,
    turn: Int,
    activity: ActivityKind,
    mode: TrainingMode,
    participants: Vector[RunnerId],
    risks: Map[RunnerId, Int],
    seed: Long,
    started: Long,
    targets: Vector[DrillTarget],
    answers: Vector[Int],
    samples: Vector[DrillSample],
    version: Int,
    priorGrades: Vector[Double],
    layoutVersion: Int = 1
)

object TrainingSession:
  given Encoder[TrainingSession] = deriveEncoder[TrainingSession]
  given Decoder[TrainingSession] = deriveDecoder[TrainingSession]
