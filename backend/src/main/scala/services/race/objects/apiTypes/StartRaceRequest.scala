package services.race.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*
import services.catalog.objects.*
import services.race.objects.*

final case class StartRaceRequest(
    careerId: CareerId,
    expectedRevision: Int,
    requestId: RequestId,
    courseId: CourseId,
    style: Style
) derives services.system.objects.Wire.Format

object StartRaceRequest:
  given Encoder[StartRaceRequest] = deriveEncoder[StartRaceRequest]
  given Decoder[StartRaceRequest] = deriveDecoder[StartRaceRequest]
