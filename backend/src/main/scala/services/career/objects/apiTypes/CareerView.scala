package services.career.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*
import services.skills.objects.*
import services.training.objects.*
import services.training.objects.apiTypes.TrainingSessionView
import services.race.objects.*
import services.race.objects.apiTypes.RaceAttemptView
import services.career.objects.*

final case class CareerView(
    careerId: CareerId,
    trainee: RunnerId,
    turn: Int,
    status: CareerStatus,
    revision: Int,
    retries: Int,
    runners: Vector[RunnerState],
    offers: Vector[SkillOffer],
    training: Vector[TrainingPreview],
    goals: Vector[CareerGoal],
    session: Option[TrainingSessionView],
    race: Option[RaceAttemptView],
    latest: Option[TurnResult],
    catalogVersion: String,
    rulesVersion: Int
) derives services.system.objects.Wire.Format

object CareerView:
  given Encoder[CareerView] = deriveEncoder[CareerView]
  given Decoder[CareerView] = deriveDecoder[CareerView]
