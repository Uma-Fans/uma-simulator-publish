package services.catalog.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.catalog.objects.*

final case class CatalogRequest(
    catalogVersion: String
) derives services.system.objects.Wire.Format

object CatalogRequest:
  given Encoder[CatalogRequest] = deriveEncoder[CatalogRequest]
  given Decoder[CatalogRequest] = deriveDecoder[CatalogRequest]
