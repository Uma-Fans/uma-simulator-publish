package services.career.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}
import services.system.objects.Wire

final case class RunnerId(value: Int)

object RunnerId:
  given Wire.Format[RunnerId] = Wire.Format(Wire.of[Int])
  given Encoder[RunnerId] = Encoder.encodeInt.contramap(_.value)
  given Decoder[RunnerId] = Decoder.decodeInt.map(RunnerId.apply)
  given KeyEncoder[RunnerId] = KeyEncoder.encodeKeyInt.contramap(_.value)
  given KeyDecoder[RunnerId] = KeyDecoder.decodeKeyInt.map(RunnerId.apply)
