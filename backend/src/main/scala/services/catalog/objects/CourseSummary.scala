package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class CourseSummary(
    courseId: CourseId,
    venue: String,
    length: Int,
    surface: Surface,
    direction: Direction,
    distance: Distance,
    pathVersion: CoursePathVersion
) derives services.system.objects.Wire.Format

object CourseSummary:
  given Encoder[CourseSummary] = deriveEncoder[CourseSummary]
  given Decoder[CourseSummary] = deriveDecoder[CourseSummary].ensure(
    _.length > 0, "Expected positive distance in metres")
