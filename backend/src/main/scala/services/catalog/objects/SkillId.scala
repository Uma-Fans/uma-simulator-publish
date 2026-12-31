package services.catalog.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}
import services.system.objects.Wire

final case class SkillId(value: Int)

object SkillId:
  given Wire.Format[SkillId] = Wire.Format(Wire.of[Int])
  given Encoder[SkillId] = Encoder.encodeInt.contramap(_.value)
  given Decoder[SkillId] = Decoder.decodeInt.map(SkillId.apply)
  given KeyEncoder[SkillId] = KeyEncoder.encodeKeyInt.contramap(_.value)
  given KeyDecoder[SkillId] = KeyDecoder.decodeKeyInt.map(SkillId.apply)
