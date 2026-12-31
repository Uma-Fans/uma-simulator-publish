package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class StartingProfile(
    characterId: CharacterId,
    profileId: ProfileId,
    slug: String,
    name: String,
    stats: Stats,
    growth: Stats,
    aptitudes: Aptitudes,
    offers: Vector[SkillId],
    uniqueVersions: Vector[SkillId],
    authored: Boolean
) derives services.system.objects.Wire.Format

object StartingProfile:
  given Encoder[StartingProfile] = deriveEncoder[StartingProfile]
  given Decoder[StartingProfile] = deriveDecoder[StartingProfile]
