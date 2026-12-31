package services.catalog.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}
import services.system.objects.Wire

final case class CharacterId(value: Int)

object CharacterId:
  given Wire.Format[CharacterId] = Wire.Format(Wire.of[Int])
  given Encoder[CharacterId] = Encoder.encodeInt.contramap(_.value)
  given Decoder[CharacterId] = Decoder.decodeInt.map(CharacterId.apply)
  given KeyEncoder[CharacterId] = KeyEncoder.encodeKeyInt.contramap(_.value)
  given KeyDecoder[CharacterId] = KeyDecoder.decodeKeyInt.map(CharacterId.apply)
