package services.system.routes

import cats.effect.IO
import cats.effect.std.Semaphore
import io.circe.Json
import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import java.security.MessageDigest
import java.util.HexFormat
import scala.concurrent.duration.*
import scala.util.control.NoStackTrace
import services.account.objects.{Session,UserId}
import services.career.objects.RequestId
import services.system.api.RuleViolation
import services.system.objects.{ErrorCode,Protocol}
import services.system.routes.Route.Invocation
import services.system.tables.Database
import services.system.objects.Wire

/** A staged command releases the snapshot before simulation. Admission and commit both
  * validate the exact login and the issue day, including when a reply already exists.
  */
final class APIMessageRouter private[system] (db: Database, routes: Map[String,Route], access: CommandAccess,
    cached: Map[String,Json], simulations: Semaphore[IO], nowMillis: IO[Long], login: LoginExchange):
  def loginMetrics(): Map[String,Long] = login.metrics

  def handle(name: String, token: String, body: Json, source: String = "local"): IO[Json] =
    for
      route <- RuleViolation.expect(routes.get(name),ErrorCode.NotFound,"Unknown operation.")
      valid = route.request.fold(body.asObject.exists(_.isEmpty))(Wire.accepts(_,body))
      _ <- RuleViolation.check(valid,ErrorCode.BadRequest,"Unexpected or missing request fields.")
      operation <- IO.fromEither(route.decode(body))
      result <- (route.policy,operation) match
        case (RoutePolicy.Cached,Invocation.Public(_)) => IO.pure(cached(name))
        case (RoutePolicy.PublicRead,Invocation.Public(run)) => db.snapshot(run)
        case (RoutePolicy.OwnedRead,Invocation.Owned(run)) =>
          db.snapshot(c => access.resolve(c,token).flatMap(session => run(session.userId)(c)))
        case (RoutePolicy.Exchange,Invocation.Account(request)) => login.signIn(source,request).map(_.asJson)
        case (RoutePolicy.EndSession,Invocation.EndSession(run)) =>
          db.transaction(c => access.resolve(c,token).flatMap(session => run(session)(c)))
        case (RoutePolicy.Command,Invocation.Owned(run)) =>
          command(name,token,body)(_.commit(None,run))
        case (RoutePolicy.Staged,Invocation.Prepared(freeze)) =>
          command(name,token,body)(_.stage(freeze))
        case _ => IO.raiseError(new IllegalStateException("Inconsistent route registration"))
    yield result

  private final class Closed(val first: Int) extends RuntimeException with NoStackTrace

  private def command(name: String, token: String, body: Json)(execute: Command => IO[Json]): IO[Json] =
    val key = body.hcursor.get[RequestId]("requestId").toOption
    val parsed = key.flatMap(id => RequestId.issueDay(id).map(day => id -> day))
    RuleViolation.expect(parsed,ErrorCode.BadRequest,"Use a dated request ID from this login.").flatMap { (id,issued) =>
      val bytes = (name + ":" + body.noSpacesSortKeys).getBytes(UTF_8)
      val fingerprint = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes))
      execute(new Command(name,token,id,issued,fingerprint)).recoverWith {
        // A rejected command rolls back every change. Preserve the observed time boundary
        // independently before reporting expiry, including after a midnight during preparation.
        case closed: Closed =>
          db.transaction(c => access.advance(c,closed.first)) *>
            IO.raiseError(RuleViolation(ErrorCode.Conflict,"Request expired. Reload the career or save list before continuing."))
      }
    }

  private final class Command(name: String, token: String, id: RequestId, issued: Int, fingerprint: String):
    private def check(first: Int, now: Long): IO[Unit] =
      val bound = first.max(Protocol.firstOpenDay(now))
      if issued < bound then IO.raiseError(new Closed(bound))
      else RuleViolation.check(issued <= Protocol.utcDay(now),ErrorCode.BadRequest,
        "Request day is in the future. Sign in again to synchronize.")

    def stage(freeze: (UserId,java.sql.Connection) => IO[IO[Route.Call]]): IO[Json] =
      db.snapshot { c =>
        for
          login <- access.resolve(c,token)
          first <- access.firstOpen(c)
          _ <- nowMillis.flatMap(check(first,_))
          saved <- access.lookup(c,login.userId,id,fingerprint)
          decision <- saved match
            case Some(_) => IO.pure(Left(login))
            case None => freeze(login.userId,c).map(work => Right(login -> work))
        yield decision
      }.flatMap {
        // A snapshot can outlive a revocation or a pruning transaction. Even a replay
        // must acquire the current admission guard, without rerunning the simulation.
        case Left(login) => commit(Some(login),_ => _ =>
          IO.raiseError(RuleViolation(ErrorCode.Conflict,"Receipt changed. Reload the career.")))
        case Right((login,work)) =>
          val busy = RuleViolation(ErrorCode.Busy,"Simulation busy. Retry shortly.")
          simulations.permit.use(_ => work).timeoutTo(2.seconds,IO.raiseError(busy))
            .flatMap(call => commit(Some(login),_ => call))
      }

    def commit(expected: Option[Session], run: UserId => Route.Call): IO[Json] =
      db.transaction { c =>
        for
          login <- access.resolve(c,token)
          _ <- RuleViolation.check(expected.forall(_ == login),ErrorCode.Unauthorized,"Sign in again.")
          _ <- access.lock(c,login)
          now <- nowMillis
          _ <- access.advance(c,Protocol.firstOpenDay(now))
          first <- access.hold(c)
          _ <- nowMillis.flatMap(check(first,_))
          saved <- access.lookup(c,login.userId,id,fingerprint)
          reply <- saved.fold(run(login.userId)(c))(IO.pure)
          _ <- IO.whenA(saved.isEmpty)(nowMillis.flatMap(at => access.record(c,login.userId,id,name,fingerprint,reply,at)))
          _ <- nowMillis.flatMap(check(first,_))
        yield reply
      }
