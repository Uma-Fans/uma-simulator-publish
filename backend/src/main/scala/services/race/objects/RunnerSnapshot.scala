package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.RunnerId
import services.catalog.objects.*

final case class RunnerSnapshot(
    runnerId: RunnerId,
    metres: Double,
    lane: Double,
    speed: Double,
    hp: Double,
    maxHp: Double,
    rank: Int,
    phase: Phase,
    spurt: Boolean,
    blocked: Boolean,
    active: Vector[SkillId],
    finishTime: Option[Double]
) derives services.system.objects.Wire.Format

object RunnerSnapshot:
  given Encoder[RunnerSnapshot] = deriveEncoder[RunnerSnapshot]
  given Decoder[RunnerSnapshot] = deriveDecoder[RunnerSnapshot]
