package services.training.objects

import io.circe.{Decoder, Encoder}

enum DrillAction derives services.system.objects.Wire.Format:
  case Run, Hurdle, Swim, Ride, Shoot, Read

object DrillAction:
  def toString(value: DrillAction): String = value.toString

  def fromString(raw: String): Either[String, DrillAction] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported DrillAction")

  given Encoder[DrillAction] = Encoder.encodeString.contramap(toString)
  given Decoder[DrillAction] = Decoder.decodeString.emap(fromString)
