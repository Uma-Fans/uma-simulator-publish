package services.account.objects.apiTypes

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}
import services.account.objects.*

final case class SignInRequest(
    name: String,
    secret: String,
    register: Boolean
) derives services.system.objects.Wire.Format

object SignInRequest:
  given Encoder[SignInRequest] = deriveEncoder[SignInRequest]
  given Decoder[SignInRequest] = deriveDecoder[SignInRequest]
