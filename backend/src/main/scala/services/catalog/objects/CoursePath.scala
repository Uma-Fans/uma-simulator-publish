package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class CoursePath(
    courseId: CourseId,
    version: String,
    width: Double,
    period: Int,
    points: Vector[CoursePoint]
) derives services.system.objects.Wire.Format

object CoursePath:
  given Encoder[CoursePath] = deriveEncoder[CoursePath]
  given Decoder[CoursePath] = deriveDecoder[CoursePath]
