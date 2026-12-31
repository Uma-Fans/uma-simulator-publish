package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class NpcPreferences(
    focus: ActivityKind,
    recovery: Int,
    social: Int
)

object NpcPreferences:
  given Encoder[NpcPreferences] = deriveEncoder[NpcPreferences]
  given Decoder[NpcPreferences] = deriveDecoder[NpcPreferences]
