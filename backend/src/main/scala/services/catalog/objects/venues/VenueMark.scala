package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class VenueMark(id: String, x: Double, y: Double, z: Double)

object VenueMark:
  given Encoder[VenueMark] = deriveEncoder[VenueMark]
  given Decoder[VenueMark] = deriveDecoder[VenueMark]
