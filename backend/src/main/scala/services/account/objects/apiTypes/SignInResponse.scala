package services.account.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.account.objects.*

final case class SignInResponse(
    token: String,
    name: String,
    expires: Long,
    local: Boolean,
    protocol: Int,
    catalogVersion: String,
    issueDay: Int,
    dayRemainingMs: Int
) derives services.system.objects.Wire.Format

object SignInResponse:
  given Encoder[SignInResponse] = deriveEncoder[SignInResponse]
  given Decoder[SignInResponse] = deriveDecoder[SignInResponse]
