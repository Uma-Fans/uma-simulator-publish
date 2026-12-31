package services.system.objects

import io.circe.{Decoder, Encoder}

enum ErrorCode derives Wire.Format:
  case BadRequest, Unauthorized, Forbidden, NotFound, Conflict, StaleRevision, InvalidStage, Unavailable, InsufficientPoints, InvalidEvidence, Incompatible, Busy, Internal

object ErrorCode:
  def toString(value: ErrorCode): String = value.toString

  def fromString(raw: String): Either[String, ErrorCode] =
    values.find(_.toString.equalsIgnoreCase(raw.trim)).toRight("Unsupported ErrorCode")

  given Encoder[ErrorCode] = Encoder.encodeString.contramap(toString)
  given Decoder[ErrorCode] = Decoder.decodeString.emap(fromString)
