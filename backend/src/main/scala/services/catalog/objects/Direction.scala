package services.catalog.objects

import io.circe.{Decoder, Encoder}

enum Direction derives services.system.objects.Wire.Format:
  case Right, Left, Straight

object Direction:
  def toString(value: Direction): String = value.toString

  def fromString(raw: String): Either[String, Direction] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported Direction")

  given Encoder[Direction] = Encoder.encodeString.contramap(toString)
  given Decoder[Direction] = Decoder.decodeString.emap(fromString)
