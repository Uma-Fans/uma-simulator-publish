package services.account.objects

import io.circe.{Decoder,Encoder}
import io.circe.generic.semiauto.{deriveDecoder,deriveEncoder}

/** Server-only identity of a single login. Never a request field or a bearer credential. */
final case class SessionHandle private[account] (private[account] val value: String)

object SessionHandle:
  private[account] given Encoder[SessionHandle] = deriveEncoder[SessionHandle]
  private[account] given Decoder[SessionHandle] = deriveDecoder[SessionHandle]
