package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class ActiveEffect(
    skillId: SkillId,
    kind: Int,
    value: Double,
    expires: Int,
    additional: Int,
    basePasses: Int
)

object ActiveEffect:
  given Encoder[ActiveEffect] = deriveEncoder[ActiveEffect]
  given Decoder[ActiveEffect] = deriveDecoder[ActiveEffect]
