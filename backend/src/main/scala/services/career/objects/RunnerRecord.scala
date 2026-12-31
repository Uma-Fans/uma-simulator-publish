package services.career.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class RunnerRecord(
    runnerId: RunnerId,
    characterId: CharacterId,
    profileId: ProfileId,
    stats: Stats,
    aptitudes: Aptitudes,
    energy: Int,
    points: Int,
    goals: Vector[GoalProgress]
) derives services.system.objects.Wire.Format

object RunnerRecord:
  given Encoder[RunnerRecord] = deriveEncoder[RunnerRecord]
  given Decoder[RunnerRecord] = deriveDecoder[RunnerRecord]
