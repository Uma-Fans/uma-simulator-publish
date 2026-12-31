package services.race.objects

import io.circe.{Decoder, Encoder}

enum AttemptStatus derives services.system.objects.Wire.Format:
  case Pending, Finished, Superseded

object AttemptStatus:
  def toString(value: AttemptStatus): String = value.toString

  def fromString(raw: String): Either[String, AttemptStatus] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported AttemptStatus")

  given Encoder[AttemptStatus] = Encoder.encodeString.contramap(toString)
  given Decoder[AttemptStatus] = Decoder.decodeString.emap(fromString)
