package services.catalog.objects

import io.circe.{Decoder, Encoder}

enum Style derives services.system.objects.Wire.Format:
  case FrontRunner, PaceChaser, LateSurger, EndCloser

object Style:
  def toString(value: Style): String = value.toString

  def fromString(raw: String): Either[String, Style] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported Style")

  given Encoder[Style] = Encoder.encodeString.contramap(toString)
  given Decoder[Style] = Decoder.decodeString.emap(fromString)
