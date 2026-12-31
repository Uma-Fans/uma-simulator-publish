package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class SkillHistory(
    used: Map[Int, Int],
    pending: Set[Int],
    middle: Int,
    passes: Int,
    frontTime: Int,
    sideTime: Int,
    closeAhead: Int,
    closeBehind: Int,
    chasing: Int
)

object SkillHistory:
  given Encoder[SkillHistory] = deriveEncoder[SkillHistory]
  given Decoder[SkillHistory] = deriveDecoder[SkillHistory]
