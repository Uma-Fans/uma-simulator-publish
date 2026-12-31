package services.account.objects

import io.circe.{Decoder, Encoder}
import io.circe.generic.semiauto.{deriveDecoder, deriveEncoder}

final case class Session(
    userId: UserId,
    expires: Long,
    private[account] val handle: SessionHandle
)

object Session:
  private[account] given Encoder[Session] = deriveEncoder[Session]
  private[account] given Decoder[Session] = deriveDecoder[Session]
