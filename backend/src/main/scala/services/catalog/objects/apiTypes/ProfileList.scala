package services.catalog.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class ProfileList(
    version: String,
    profiles: Vector[StartingProfile],
    activities: Vector[ActivityDefinition],
    courses: Vector[CourseSummary],
    skillNames: Map[SkillId, String]
) derives services.system.objects.Wire.Format

object ProfileList:
  given Encoder[ProfileList] = deriveEncoder[ProfileList]
  given Decoder[ProfileList] = deriveDecoder[ProfileList]
