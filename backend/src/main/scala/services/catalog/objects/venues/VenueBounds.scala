package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class VenueBounds(minX: Double, maxX: Double, minZ: Double, maxZ: Double)

object VenueBounds:
  given Encoder[VenueBounds] = deriveEncoder[VenueBounds]
  given Decoder[VenueBounds] = deriveDecoder[VenueBounds]
