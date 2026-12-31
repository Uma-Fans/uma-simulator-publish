package services.skills.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.SkillId

final case class SkillBook(
    learned: Vector[SkillId],
    hints: Map[SkillId, Int]
) derives services.system.objects.Wire.Format

object SkillBook:
  given Encoder[SkillBook] = deriveEncoder[SkillBook]
  given Decoder[SkillBook] = deriveDecoder[SkillBook]
