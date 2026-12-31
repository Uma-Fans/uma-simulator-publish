package services.career.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.training.objects.*
import services.race.objects.*

final case class TurnResult(
    turn: Int,
    actions: Vector[ActionResult],
    race: Option[RaceResult],
    otherEvents: Vector[RaceResult],
    workout: Option[TrainingReport] = None
) derives services.system.objects.Wire.Format

object TurnResult:
  given Encoder[TurnResult] = deriveEncoder[TurnResult]
  given Decoder[TurnResult] = deriveDecoder[TurnResult]
