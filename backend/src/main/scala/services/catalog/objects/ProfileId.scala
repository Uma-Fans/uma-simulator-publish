package services.catalog.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}
import services.system.objects.Wire

final case class ProfileId(value: Int)

object ProfileId:
  given Wire.Format[ProfileId] = Wire.Format(Wire.of[Int])
  given Encoder[ProfileId] = Encoder.encodeInt.contramap(_.value)
  given Decoder[ProfileId] = Decoder.decodeInt.map(ProfileId.apply)
  given KeyEncoder[ProfileId] = KeyEncoder.encodeKeyInt.contramap(_.value)
  given KeyDecoder[ProfileId] = KeyDecoder.decodeKeyInt.map(ProfileId.apply)
