package services.catalog.objects

import io.circe.{Decoder, Encoder}

enum Grade derives services.system.objects.Wire.Format:
  case S, A, B, C, D, E, F, G

object Grade:
  def toString(value: Grade): String = value.toString

  def fromString(raw: String): Either[String, Grade] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported Grade")

  given Encoder[Grade] = Encoder.encodeString.contramap(toString)
  given Decoder[Grade] = Decoder.decodeString.emap(fromString)
