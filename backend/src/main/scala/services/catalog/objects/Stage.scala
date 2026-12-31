package services.catalog.objects

import io.circe.{Decoder, Encoder}

enum Stage derives services.system.objects.Wire.Format:
  case Qualifier, Cup, Classic, Semifinal, Final

object Stage:
  def toString(value: Stage): String = value.toString

  def fromString(raw: String): Either[String, Stage] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported Stage")

  given Encoder[Stage] = Encoder.encodeString.contramap(toString)
  given Decoder[Stage] = Decoder.decodeString.emap(fromString)
