package services.catalog.objects.venues

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class VenueCatalog(current: Int, layouts: Map[Int,VenueLayout])

object VenueCatalog:
  given Encoder[VenueCatalog] = deriveEncoder[VenueCatalog]
  given Decoder[VenueCatalog] = deriveDecoder[VenueCatalog]
