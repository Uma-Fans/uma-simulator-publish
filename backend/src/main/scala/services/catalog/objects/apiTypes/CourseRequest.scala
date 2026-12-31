package services.catalog.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class CourseRequest(
    courseId: CourseId,
    catalogVersion: Option[String] = None
) derives services.system.objects.Wire.Format

object CourseRequest:
  given Encoder[CourseRequest] = deriveEncoder[CourseRequest]
  given Decoder[CourseRequest] = deriveDecoder[CourseRequest]
