package services.training.objects.apiTypes

import io.circe.{Encoder,Decoder}
import io.circe.generic.semiauto.{deriveEncoder,deriveDecoder}
import services.career.objects.{ActionResult,RunnerRecord}
import services.skills.objects.SkillBook

final case class WorkoutChange(runner: RunnerRecord, book: SkillBook, action: ActionResult)

object WorkoutChange:
  given Encoder[WorkoutChange] = deriveEncoder[WorkoutChange]
  given Decoder[WorkoutChange] = deriveDecoder[WorkoutChange]
