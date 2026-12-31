package services.catalog.objects

import io.circe.{Decoder, Encoder}

enum ActivityKind derives services.system.objects.Wire.Format:
  case Sprint, Swimming, Cycling, Football, Study

object ActivityKind:
  def toString(value: ActivityKind): String = value.toString

  def fromString(raw: String): Either[String, ActivityKind] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported ActivityKind")

  given Encoder[ActivityKind] = Encoder.encodeString.contramap(toString)
  given Decoder[ActivityKind] = Decoder.decodeString.emap(fromString)
