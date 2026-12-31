package services.career.objects

import io.circe.{Decoder, Encoder}

enum CareerStatus derives services.system.objects.Wire.Format:
  case Exploring, Training, Racing, AwaitingRetry, Champion, Ended

object CareerStatus:
  def toString(value: CareerStatus): String = value.toString

  def fromString(raw: String): Either[String, CareerStatus] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported CareerStatus")

  given Encoder[CareerStatus] = Encoder.encodeString.contramap(toString)
  given Decoder[CareerStatus] = Decoder.decodeString.emap(fromString)
