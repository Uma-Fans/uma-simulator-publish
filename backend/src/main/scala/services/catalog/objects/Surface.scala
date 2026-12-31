package services.catalog.objects

import io.circe.{Decoder, Encoder}

enum Surface derives services.system.objects.Wire.Format:
  case Turf, Dirt

object Surface:
  def toString(value: Surface): String = value.toString

  def fromString(raw: String): Either[String, Surface] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported Surface")

  given Encoder[Surface] = Encoder.encodeString.contramap(toString)
  given Decoder[Surface] = Decoder.decodeString.emap(fromString)
