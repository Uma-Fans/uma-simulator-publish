package services.account.objects.apiTypes

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

final case class SignOutResponse(signedOut: Boolean) derives services.system.objects.Wire.Format

object SignOutResponse:
  given Encoder[SignOutResponse] = deriveEncoder[SignOutResponse]
  given Decoder[SignOutResponse] = deriveDecoder[SignOutResponse]
