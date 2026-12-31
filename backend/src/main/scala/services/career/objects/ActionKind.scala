package services.career.objects

import io.circe.{Decoder, Encoder}

enum ActionKind derives services.system.objects.Wire.Format:
  case Train, Rest, Race

object ActionKind:
  def toString(value: ActionKind): String = value.toString

  def fromString(raw: String): Either[String, ActionKind] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported ActionKind")

  given Encoder[ActionKind] = Encoder.encodeString.contramap(toString)
  given Decoder[ActionKind] = Decoder.decodeString.emap(fromString)
