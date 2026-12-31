package services.race.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}
import services.system.objects.Wire

final case class AttemptId(value: String)

object AttemptId:
  given Wire.Format[AttemptId] = Wire.Format(Wire.of[String])
  given Encoder[AttemptId] = Encoder.encodeString.contramap(_.value)
  given Decoder[AttemptId] = Decoder.decodeString.map(AttemptId.apply)
  given KeyEncoder[AttemptId] = KeyEncoder.encodeKeyString.contramap(_.value)
  given KeyDecoder[AttemptId] = KeyDecoder.decodeKeyString.map(AttemptId.apply)
