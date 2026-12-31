package services.account.routes

import cats.effect.IO
import services.account.api.{PrepareLoginMessage,SignInMessage,SignOutMessage}
import services.account.objects.apiTypes.{SignInRequest,SignInResponse,SignOutResponse}
import services.account.utils.LoginLimit
import services.system.routes.{LoginExchange,Route}
import services.system.tables.Database

object AccountRoutes:
  val apiMessages: List[Route] = List(
    Route.exchange[SignInMessage],
    Route.endSession[SignOutResponse,SignOutMessage](SignOutMessage.apply))

  /** Static route discovery never allocates password workers. One limit belongs to one running router. */
  def login(db: Database, launchSecret: Option[String]): IO[LoginExchange] =
    LoginLimit.create().map { limit =>
      new LoginExchange:
        def metrics: Map[String,Long] = limit.metrics
        def signIn(source: String, q: SignInRequest): IO[SignInResponse] =
          def lookup(request: SignInRequest) = db.snapshot(c => PrepareLoginMessage(request,launchSecret).plan(c))
          def issue(verified: SignInMessage) = db.transaction(c => verified.plan(c))
          if launchSecret.isDefined then lookup(q).flatten.flatMap(issue)
          else db.withLoginSlot(limit.busy[SignInResponse])(limit.signIn(source,q)(lookup)(issue))
    }
