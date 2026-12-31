package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class TrainingSplit(
    action: DrillAction,
    elapsedMs: Option[Int],
    grade: Double
) derives services.system.objects.Wire.Format

object TrainingSplit:
  given Encoder[TrainingSplit] = deriveEncoder[TrainingSplit]
  given Decoder[TrainingSplit] = deriveDecoder[TrainingSplit]
