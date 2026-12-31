package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class TrainingPreview(
    activity: ActivityKind,
    risk: Int,
    standard: Stats,
    points: Int,
    energy: Int
) derives services.system.objects.Wire.Format

object TrainingPreview:
  given Encoder[TrainingPreview] = deriveEncoder[TrainingPreview]
  given Decoder[TrainingPreview] = deriveDecoder[TrainingPreview]
