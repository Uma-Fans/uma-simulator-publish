package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class CareerGoal(
    turn: Int,
    courseId: CourseId,
    top: Int,
    stage: Stage
) derives services.system.objects.Wire.Format

object CareerGoal:
  given Encoder[CareerGoal] = deriveEncoder[CareerGoal]
  given Decoder[CareerGoal] = deriveDecoder[CareerGoal]
