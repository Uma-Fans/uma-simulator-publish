package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class CatalogData(
    profiles: Vector[StartingProfile],
    skills: Vector[SkillDefinition],
    schedules: Vector[Schedule],
    activities: Vector[ActivityDefinition],
    courses: Vector[CourseLayout]
)

object CatalogData:
  given Encoder[CatalogData] = deriveEncoder[CatalogData]
  given Decoder[CatalogData] = deriveDecoder[CatalogData]
