package services.career.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*
import services.race.objects.*

final case class GoalProgress(
    goal: CareerGoal,
    position: Int,
    attemptId: AttemptId
) derives services.system.objects.Wire.Format

object GoalProgress:
  given Encoder[GoalProgress] = deriveEncoder[GoalProgress]
  given Decoder[GoalProgress] = deriveDecoder[GoalProgress]
