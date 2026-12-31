package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class DrillTarget(
    action: DrillAction,
    start: FieldPoint,
    finish: FieldPoint,
    radius: Double,
    parMs: Int,
    prompt: String,
    books: Vector[StudyBook],
    startId: String,
    finishId: String
) derives services.system.objects.Wire.Format

object DrillTarget:
  given Encoder[DrillTarget] = deriveEncoder[DrillTarget]
  given Decoder[DrillTarget] = deriveDecoder[DrillTarget]
