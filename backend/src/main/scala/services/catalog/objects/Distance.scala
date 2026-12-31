package services.catalog.objects

import io.circe.{Decoder, Encoder}

enum Distance derives services.system.objects.Wire.Format:
  case Sprint, Mile, Medium, Long

object Distance:
  def toString(value: Distance): String = value.toString

  def fromString(raw: String): Either[String, Distance] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported Distance")

  given Encoder[Distance] = Encoder.encodeString.contramap(toString)
  given Decoder[Distance] = Decoder.decodeString.emap(fromString)
