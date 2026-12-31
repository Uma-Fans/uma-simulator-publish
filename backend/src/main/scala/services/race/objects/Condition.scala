package services.race.objects

import io.circe.{Decoder, Encoder}

enum Condition derives services.system.objects.Wire.Format:
  case Firm, Good, Soft, Heavy

object Condition:
  def toString(value: Condition): String = value.toString

  def fromString(raw: String): Either[String, Condition] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported Condition")

  given Encoder[Condition] = Encoder.encodeString.contramap(toString)
  given Decoder[Condition] = Decoder.decodeString.emap(fromString)
