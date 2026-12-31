package services.catalog.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}
import services.system.objects.Wire

final case class CourseId(value: Int)

object CourseId:
  given Wire.Format[CourseId] = Wire.Format(Wire.of[Int])
  given Encoder[CourseId] = Encoder.encodeInt.contramap(_.value)
  given Decoder[CourseId] = Decoder.decodeInt.map(CourseId.apply)
  given KeyEncoder[CourseId] = KeyEncoder.encodeKeyInt.contramap(_.value)
  given KeyDecoder[CourseId] = KeyDecoder.decodeKeyInt.map(CourseId.apply)
