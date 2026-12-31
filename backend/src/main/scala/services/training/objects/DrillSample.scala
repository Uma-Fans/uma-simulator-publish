package services.training.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class DrillSample(
    trace: Vector[DrillPoint],
    book: Option[FieldPoint],
    objectId: String
) derives services.system.objects.Wire.Format

object DrillSample:
  given Encoder[DrillSample] = deriveEncoder[DrillSample]
  given Decoder[DrillSample] = deriveDecoder[DrillSample]
