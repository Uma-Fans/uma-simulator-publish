package services.race.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*
import services.race.objects.*

final case class RaceHistoryRequest(
    careerId: CareerId,
    attemptId: AttemptId
) derives services.system.objects.Wire.Format

object RaceHistoryRequest:
  given Encoder[RaceHistoryRequest] = deriveEncoder[RaceHistoryRequest]
  given Decoder[RaceHistoryRequest] = deriveDecoder[RaceHistoryRequest]
