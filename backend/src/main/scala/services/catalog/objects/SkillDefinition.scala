package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class SkillDefinition(
    id: SkillId,
    name: String,
    cost: Option[Int],
    activation: Int,
    description: String,
    groups: Vector[ConditionGroup]
)

object SkillDefinition:
  given Encoder[SkillDefinition] = deriveEncoder[SkillDefinition]
  given Decoder[SkillDefinition] = deriveDecoder[SkillDefinition]
