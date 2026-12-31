package services.race.objects

import io.circe.{Decoder, Encoder}
import services.system.objects.Wire

/** Stable source codes are also the protocol-3 integers. Never derive them from ordinal. */
enum Weather(val code: Int):
  case Sunny extends Weather(1)
  case Cloudy extends Weather(2)
  case Rainy extends Weather(3)
  case Snowy extends Weather(4)

object Weather:
  def fromCode(code: Int): Either[String,Weather] =
    values.find(_.code == code).toRight("Unsupported weather")

  given Wire.Format[Weather] = Wire.Format(Wire.of[Int])
  given Encoder[Weather] = Encoder.encodeInt.contramap(_.code)
  given Decoder[Weather] = Decoder.decodeInt.emap(fromCode)
