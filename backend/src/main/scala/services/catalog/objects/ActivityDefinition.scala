package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class ActivityDefinition(
    kind: ActivityKind,
    facility: String,
    base: Stats,
    points: Int,
    energy: Int
) derives services.system.objects.Wire.Format

object ActivityDefinition:
  given Encoder[ActivityDefinition] = deriveEncoder[ActivityDefinition]
  given Decoder[ActivityDefinition] = deriveDecoder[ActivityDefinition]
