package services.training.objects

import io.circe.{Decoder, Encoder}

enum TrainingMode derives services.system.objects.Wire.Format:
  case Manual, Automatic

object TrainingMode:
  def toString(value: TrainingMode): String = value.toString

  def fromString(raw: String): Either[String, TrainingMode] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported TrainingMode")

  given Encoder[TrainingMode] = Encoder.encodeString.contramap(toString)
  given Decoder[TrainingMode] = Decoder.decodeString.emap(fromString)
