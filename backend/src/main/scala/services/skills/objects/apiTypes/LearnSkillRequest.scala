package services.skills.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.SkillId
import services.career.objects.*
import services.skills.objects.*

final case class LearnSkillRequest(
    careerId: CareerId,
    expectedRevision: Int,
    requestId: RequestId,
    skillId: SkillId
) derives services.system.objects.Wire.Format

object LearnSkillRequest:
  given Encoder[LearnSkillRequest] = deriveEncoder[LearnSkillRequest]
  given Decoder[LearnSkillRequest] = deriveDecoder[LearnSkillRequest]
