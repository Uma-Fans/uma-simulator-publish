package services.skills.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.SkillId

final case class SkillOffer(
    skillId: SkillId,
    name: String,
    cost: Int,
    hint: Int,
    learned: Boolean,
    exclusive: Boolean,
    description: String
) derives services.system.objects.Wire.Format

object SkillOffer:
  given Encoder[SkillOffer] = deriveEncoder[SkillOffer]
  given Decoder[SkillOffer] = deriveDecoder[SkillOffer]
