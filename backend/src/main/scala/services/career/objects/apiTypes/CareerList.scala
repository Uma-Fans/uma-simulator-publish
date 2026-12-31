package services.career.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.career.objects.*

final case class CareerList(
    careers: Vector[CareerSummary]
) derives services.system.objects.Wire.Format

object CareerList:
  given Encoder[CareerList] = deriveEncoder[CareerList]
  given Decoder[CareerList] = deriveDecoder[CareerList]
