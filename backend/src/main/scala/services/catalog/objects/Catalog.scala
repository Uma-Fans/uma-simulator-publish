package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class Catalog(
    version: String,
    profiles: Map[ProfileId, StartingProfile],
    skills: Map[SkillId, SkillDefinition],
    schedules: Map[CharacterId, Schedule],
    activities: Vector[ActivityDefinition],
    courses: Map[CourseId, CourseLayout]
)

object Catalog:
  given Encoder[Catalog] = deriveEncoder[Catalog]
  given Decoder[Catalog] = deriveDecoder[Catalog]
