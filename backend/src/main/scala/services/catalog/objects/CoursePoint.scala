package services.catalog.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class CoursePoint(
    metres: Double,
    x: Double,
    y: Double,
    z: Double,
    yaw: Double,
    curvature: Double,
    surface: Surface
) derives services.system.objects.Wire.Format

object CoursePoint:
  given Encoder[CoursePoint] = deriveEncoder[CoursePoint]
  given Decoder[CoursePoint] = deriveDecoder[CoursePoint]
