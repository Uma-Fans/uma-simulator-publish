package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.RunnerId
import services.catalog.objects.*

final case class RaceEntry(
    runnerId: RunnerId,
    profileId: ProfileId,
    style: Style,
    stats: Stats,
    aptitudes: Aptitudes,
    skills: Vector[SkillId]
) derives services.system.objects.Wire.Format

object RaceEntry:
  given Encoder[RaceEntry] = deriveEncoder[RaceEntry]
  given Decoder[RaceEntry] = deriveDecoder[RaceEntry]
