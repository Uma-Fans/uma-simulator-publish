package services.system.routes

import cats.effect.IO
import services.account.objects.apiTypes.{SignInRequest, SignInResponse}

/** Account-owned admission and verification, bound at startup alongside command access. */
trait LoginExchange:
  def signIn(source: String, request: SignInRequest): IO[SignInResponse]
  def metrics: Map[String,Long]
