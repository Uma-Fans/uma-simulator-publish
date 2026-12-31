package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class RaceSnapshot(
    attemptId: AttemptId,
    tick: Int,
    accepted: Int,
    field: Vector[RunnerSnapshot],
    finished: Boolean
) derives services.system.objects.Wire.Format

object RaceSnapshot:
  given Encoder[RaceSnapshot] = deriveEncoder[RaceSnapshot]
  given Decoder[RaceSnapshot] = deriveDecoder[RaceSnapshot]
