package services.race.objects

import io.circe.{Decoder, Encoder}
import services.system.objects.Wire

/** Only the four playable seasons belong to a race. Source skill predicates also mention 5. */
enum RaceSeason(val code: Int):
  case Spring extends RaceSeason(1)
  case Summer extends RaceSeason(2)
  case Autumn extends RaceSeason(3)
  case Winter extends RaceSeason(4)

object RaceSeason:
  def fromCode(code: Int): Either[String,RaceSeason] =
    values.find(_.code == code).toRight("Unsupported race season")

  given Wire.Format[RaceSeason] = Wire.Format(Wire.of[Int])
  given Encoder[RaceSeason] = Encoder.encodeInt.contramap(_.code)
  given Decoder[RaceSeason] = Decoder.decodeInt.emap(fromCode)
