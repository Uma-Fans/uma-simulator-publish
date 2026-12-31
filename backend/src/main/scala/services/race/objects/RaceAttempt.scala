package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*
import services.catalog.objects.*

final case class RaceAttempt(
    careerId: CareerId,
    turn: Int,
    setup: RaceSetup,
    goal: Option[CareerGoal],
    status: AttemptStatus,
    result: Option[RaceResult],
    tick: Int,
    inputs: Vector[AppliedInput],
    otherEvents: Vector[RaceResult]
)

object RaceAttempt:
  given Encoder[RaceAttempt] = deriveEncoder[RaceAttempt]
  given Decoder[RaceAttempt] = deriveDecoder[RaceAttempt]
