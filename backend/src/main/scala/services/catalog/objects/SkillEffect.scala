package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class SkillEffect(
    kind: Int,
    amount: Int,
    target: Int,
    detail: Int,
    additional: Int
)

object SkillEffect:
  given Encoder[SkillEffect] = deriveEncoder[SkillEffect]
  given Decoder[SkillEffect] = deriveDecoder[SkillEffect]
