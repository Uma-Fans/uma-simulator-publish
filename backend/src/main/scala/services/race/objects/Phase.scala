package services.race.objects

import io.circe.{Decoder, Encoder}

enum Phase derives services.system.objects.Wire.Format:
  case Early, Middle, Late, Final

object Phase:
  def toString(value: Phase): String = value.toString

  def fromString(raw: String): Either[String, Phase] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported Phase")

  given Encoder[Phase] = Encoder.encodeString.contramap(toString)
  given Decoder[Phase] = Decoder.decodeString.emap(fromString)
