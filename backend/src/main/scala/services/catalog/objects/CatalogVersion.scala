package services.catalog.objects

import io.circe.{Decoder, Encoder}

final case class CatalogVersion private (value: String)

object CatalogVersion:
  def fromString(raw: String): Either[String,CatalogVersion] =
    Either.cond(raw.matches("[0-9a-f]{24}"), CatalogVersion(raw), "Invalid catalog fingerprint")

  given Encoder[CatalogVersion] = Encoder.encodeString.contramap(_.value)
  given Decoder[CatalogVersion] = Decoder.decodeString.emap(fromString)
