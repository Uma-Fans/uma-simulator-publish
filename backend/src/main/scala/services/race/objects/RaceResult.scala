package services.race.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class RaceResult(
    attemptId: AttemptId,
    courseId: CourseId,
    order: Vector[Finish],
    ticks: Int
) derives services.system.objects.Wire.Format

object RaceResult:
  given Encoder[RaceResult] = deriveEncoder[RaceResult]
  given Decoder[RaceResult] = deriveDecoder[RaceResult]
