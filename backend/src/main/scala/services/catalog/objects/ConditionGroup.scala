package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class ConditionGroup(
    condition: String,
    precondition: Option[String],
    baseTime: Int,
    cooldown: Int,
    effects: Vector[SkillEffect]
)

object ConditionGroup:
  given Encoder[ConditionGroup] = deriveEncoder[ConditionGroup]
  given Decoder[ConditionGroup] = deriveDecoder[ConditionGroup]
