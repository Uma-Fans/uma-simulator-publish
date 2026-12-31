package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.CareerId
import services.catalog.objects.CareerGoal

/** A cursor and a frozen field. Only RaceAttempt carries a verified input history. */
final case class RaceAttemptHeader(
    careerId: CareerId,
    turn: Int,
    setup: RaceSetup,
    goal: Option[CareerGoal],
    status: AttemptStatus,
    result: Option[RaceResult],
    tick: RaceTick,
    lastSequence: Int,
    otherEvents: Vector[RaceResult]
)

object RaceAttemptHeader:
  given Encoder[RaceAttemptHeader] = deriveEncoder[RaceAttemptHeader]
  given Decoder[RaceAttemptHeader] = deriveDecoder[RaceAttemptHeader]
