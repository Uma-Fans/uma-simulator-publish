package services.career.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}
import services.system.objects.Wire

final case class CareerId(value: String)

object CareerId:
  given Wire.Format[CareerId] = Wire.Format(Wire.of[String])
  given Encoder[CareerId] = Encoder.encodeString.contramap(_.value)
  given Decoder[CareerId] = Decoder.decodeString.map(CareerId.apply)
  given KeyEncoder[CareerId] = KeyEncoder.encodeKeyString.contramap(_.value)
  given KeyDecoder[CareerId] = KeyDecoder.decodeKeyString.map(CareerId.apply)
