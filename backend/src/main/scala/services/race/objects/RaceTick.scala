package services.race.objects

import io.circe.{Decoder, Encoder}

/** A durable simulation position. The sequence of the latest control is independent. */
final case class RaceTick private (value: Int)

object RaceTick:
  def fromInt(value: Int): Either[String,RaceTick] =
    Either.cond(value >= 0 && value <= RaceLimits.MaxTicks, RaceTick(value), "Invalid race tick")

  given Encoder[RaceTick] = Encoder.encodeInt.contramap(_.value)
  given Decoder[RaceTick] = Decoder.decodeInt.emap(fromInt)
