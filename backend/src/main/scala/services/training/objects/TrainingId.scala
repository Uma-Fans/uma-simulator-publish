package services.training.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}
import services.system.objects.Wire

final case class TrainingId(value: String)

object TrainingId:
  given Wire.Format[TrainingId] = Wire.Format(Wire.of[String])
  given Encoder[TrainingId] = Encoder.encodeString.contramap(_.value)
  given Decoder[TrainingId] = Decoder.decodeString.map(TrainingId.apply)
  given KeyEncoder[TrainingId] = KeyEncoder.encodeKeyString.contramap(_.value)
  given KeyDecoder[TrainingId] = KeyDecoder.decodeKeyString.map(TrainingId.apply)
