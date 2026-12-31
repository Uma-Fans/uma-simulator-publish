package services.race.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*
import services.catalog.objects.*
import services.race.objects.*

final case class RaceAttemptView(
    attemptId: AttemptId,
    courseId: CourseId,
    pathVersion: String,
    field: Vector[RaceEntry],
    controlled: RunnerId,
    goal: Option[CareerGoal],
    result: Option[RaceResult],
    revision: Int,
    tick: Int,
    condition: Condition,
    season: RaceSeason,
    weather: Weather
) derives services.system.objects.Wire.Format

object RaceAttemptView:
  given Encoder[RaceAttemptView] = deriveEncoder[RaceAttemptView]
  given Decoder[RaceAttemptView] = deriveDecoder[RaceAttemptView]
