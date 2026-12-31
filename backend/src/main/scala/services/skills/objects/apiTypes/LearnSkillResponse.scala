package services.skills.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.SkillId
import services.skills.objects.*

final case class LearnSkillResponse(
    skillId: SkillId,
    cost: Int,
    points: Int,
    revision: Int
) derives services.system.objects.Wire.Format

object LearnSkillResponse:
  given Encoder[LearnSkillResponse] = deriveEncoder[LearnSkillResponse]
  given Decoder[LearnSkillResponse] = deriveDecoder[LearnSkillResponse]
