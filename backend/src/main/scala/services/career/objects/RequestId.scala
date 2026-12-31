package services.career.objects

import io.circe.{Decoder, Encoder, KeyDecoder, KeyEncoder}
import services.system.objects.Wire

final case class RequestId(value: String)

object RequestId:
  given Wire.Format[RequestId] = Wire.Format(Wire.of[String])
  // The separator was outside protocol 2's alphabet. No legacy key can alias a dated one.
  private val dated = """(0|[1-9][0-9]{0,7})[.][0-9a-f]{32}""".r
  def issueDay(id: RequestId): Option[Int] = id.value match
    case dated(day) => day.toIntOption
    case _ => None

  given Encoder[RequestId] = Encoder.encodeString.contramap(_.value)
  given Decoder[RequestId] = Decoder.decodeString.map(RequestId.apply)
  given KeyEncoder[RequestId] = KeyEncoder.encodeKeyString.contramap(_.value)
  given KeyDecoder[RequestId] = KeyDecoder.decodeKeyString.map(RequestId.apply)
