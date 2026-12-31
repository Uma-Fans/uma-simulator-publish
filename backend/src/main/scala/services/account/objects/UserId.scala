package services.account.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}

final case class UserId(value: String)

object UserId:
  given Encoder[UserId] = Encoder.encodeString.contramap(_.value)
  given Decoder[UserId] = Decoder.decodeString.map(UserId.apply)
  given KeyEncoder[UserId] = KeyEncoder.encodeKeyString.contramap(_.value)
  given KeyDecoder[UserId] = KeyDecoder.decodeKeyString.map(UserId.apply)
