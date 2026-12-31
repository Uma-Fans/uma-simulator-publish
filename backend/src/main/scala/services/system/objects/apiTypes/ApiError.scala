package services.system.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.system.objects.*

final case class ApiError(
    code: ErrorCode,
    message: String
) derives services.system.objects.Wire.Format

object ApiError:
  given Encoder[ApiError] = deriveEncoder[ApiError]
  given Decoder[ApiError] = deriveDecoder[ApiError]
