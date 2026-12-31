package services.system.routes

import cats.effect.{Deferred, IO}
import com.comcast.ip4s.IpAddress
import fs2.Stream
import io.circe.Json
import io.circe.parser.parse
import io.circe.syntax.*
import java.nio.charset.StandardCharsets.UTF_8
import scala.concurrent.duration.*
import org.http4s.*
import org.http4s.dsl.io.*
import org.http4s.headers.`Content-Type`
import org.http4s.server.websocket.WebSocketBuilder2
import org.http4s.websocket.WebSocketFrame
import org.typelevel.ci.CIStringSyntax
import java.sql.SQLException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicLong
import scala.jdk.CollectionConverters.*
import services.system.Schema
import services.system.utils.{Cleanup,ControlMessages,Diagnostics,Drain,Latency}
import services.system.api.RuleViolation
import services.system.objects.{ErrorCode, Protocol}
import services.system.objects.apiTypes.ApiError
import services.system.tables.Database

/** Native clients only. Tokens never travel in request paths or query strings. */
final class GameHttp(db: Database, router: APIMessageRouter, streams: StreamBinding, diagnostics: Boolean,
    private[system] val drain: Drain, proxy: Option[IpAddress] = None):
  private val log = org.slf4j.LoggerFactory.getLogger(getClass)
  private[system] val pruning = Cleanup("prune")
  private[system] val expiry = Cleanup("expire")
  private val ids = AtomicLong()
  private val errors = ConcurrentHashMap[String,AtomicLong]()
  private val requests = ConcurrentHashMap[String,Latency]()
  private val known = PublicApi.byName.keySet ++ StreamBinding.Modes
  private val limit = 32 * 1024

  def app(ws: WebSocketBuilder2[IO]): HttpApp[IO] =
    HttpRoutes.of[IO] {
      case GET -> Root / "health" =>
        IO.pure(reply(Status.Ok,Json.obj("protocol" -> Protocol.Version.asJson, "local" -> db.local.asJson)))
      case GET -> Root / "ready" =>
        drain.readiness(Schema.ready(db)).map { ready =>
          reply(if ready then Status.Ok else Status.ServiceUnavailable,Json.obj("ready" -> ready.asJson))
        }
      case req @ GET -> Root / "diagnostics" if diagnostics && req.remoteAddr.exists(_.isLoopback) =>
        val timings = requests.asScala.iterator.flatMap((route,time) => time.report(route)).toMap
        val failures = errors.asScala.iterator.map((key,value) => key -> value.get()).toMap
        IO.pure(reply(Status.Ok,(db.metrics ++ router.loginMetrics() ++ streams.metrics ++ timings ++ failures ++
          pruning.metrics ++ expiry.metrics ++ drain.metrics).asJson))
      case req @ POST -> Root / "api" / Protocol.Path / operation =>
        guarded(req,operation) { (source,_) =>
          for
            _ <- RuleViolation.check(req.contentType.exists(_.mediaType == MediaType.application.json),
              ErrorCode.BadRequest,"Expected JSON.")
            bytes <- req.body.take(limit+1L).compile.to(Array)
            _ <- RuleViolation.check(bytes.length <= limit,ErrorCode.BadRequest,"Request too large.")
            json <- IO.fromEither(parse(new String(bytes,UTF_8)).left.map(_ =>
              RuleViolation(ErrorCode.BadRequest,"Invalid JSON.")))
            response <- router.handle(operation,bearer(req),json,source)
          yield reply(Status.Ok,response)
        }
      case req @ GET -> Root / "api" / Protocol.Path / mode / career / attempt / version
          if StreamBinding.Modes(mode) =>
        guarded(req,mode) { (_,correlation) =>
          val replay = mode == StreamBinding.Replay
          for
            started <- IO.monotonic
            binding <- streams.open(bearer(req),career,attempt,version,replay,req.params.get(StreamBinding.Input).contains(StreamBinding.Manual))
            response <- ws.withDefragment(false).build { (incoming: Stream[IO,WebSocketFrame]) =>
              val opened = IO.monotonic.map(now =>
                log.debug(s"id=$correlation route=$mode status=101 durationUs=${(now-started).toMicros}"))
              Stream.eval(opened *> Deferred[IO,Either[Throwable,Unit]]).flatMap { closed =>
                val inputs = ControlMessages.read(incoming,replay).onFinalizeCase {
                  case cats.effect.Resource.ExitCase.Succeeded => closed.complete(Right(())).void
                  case _ => IO.unit
                }
                val frames = drain.interruptOnStop(binding(inputs).interruptWhen(closed.get))
                  .map(s => WebSocketFrame.Text(s.noSpaces): WebSocketFrame)
                  .handleErrorWith(e => Stream.emit(WebSocketFrame.Text(error(e,correlation,mode)._2.noSpaces)))
                // Replays have no controls. A ping elicits a pong before Ember's 60 s read timeout.
                val outgoing = if replay then
                  frames.mergeHaltL(Stream.awakeEvery[IO](20.seconds).as(WebSocketFrame.Ping()))
                else frames
                // Some clients drop buffered messages on a close frame in the same socket poll.
                drain.connection(outgoing ++ Stream.sleep_[IO](750.millis) ++ Stream.emit(WebSocketFrame.Close()))
              }
            }
          yield response
        }
      // A retired protocol must never reach a decoder, an account lookup or a write.
      case req if req.uri.path.renderString.startsWith("/api/v") &&
          !req.uri.path.renderString.startsWith("/api/" + Protocol.Path + "/") =>
        IO.pure(reply(Status.Conflict,ApiError(ErrorCode.Incompatible,
          s"Update the client and server together. This service uses protocol ${Protocol.Version}.").asJson))
    }.orNotFound

  private def guarded(req: Request[IO], name: String)(run: (String,Long) => IO[Response[IO]]): IO[Response[IO]] =
    val route = if known(name) then name else "unknown"
    val correlation = ids.incrementAndGet()
    val host = req.headers.get(ci"Host").map(_.head.value)
    val sameOrigin = req.headers.get(ci"Origin").forall(_.forall(o =>
      host.exists(h => o.value == "https://" + h || (db.local && o.value == "http://" + h))))
    val operation = RuleViolation.check(sameOrigin,ErrorCode.Forbidden,"Unrecognized origin.") *>
      GameHttp.clientAddress(req.remoteAddr,proxy,req.headers.get(ci"X-Real-IP").toList.flatMap(_.toList.map(_.value)))
        .flatMap(source => run(source,correlation))
    drain.request(operation).handleError { e =>
      val (status,json) = error(e,correlation,route)
      reply(status,json)
    }.timed.map { (elapsed,response) =>
      requests.computeIfAbsent(route,_ => Latency()).record(elapsed.toNanos)
      // The WebSocket builder returns a fallback HTTP response before the actual upgrade.
      val upgrade = req.method == GET && req.headers.get(ci"Upgrade").nonEmpty && response.status == Status.NotImplemented
      if !upgrade then log.debug(s"id=$correlation route=$route status=${response.status.code} durationUs=${elapsed.toMicros}")
      response.putHeaders(Header.Raw(ci"X-Request-Id",correlation.toString))
    }

  private def bearer(req: Request[IO]): String =
    req.headers.get(ci"Authorization").map(_.head.value).filter(_.startsWith("Bearer "))
      .fold("")(_.drop(7))

  private def reply(status: Status, body: Json): Response[IO] =
    Response[IO](status).withEntity(body.noSpaces)
      .putHeaders(`Content-Type`(MediaType.application.json),Header.Raw(ci"Cache-Control","no-store"))

  private def error(e: Throwable, correlation: Long, route: String): (Status,Json) =
    val result = classify(e,correlation,route)
    val code = result._2.hcursor.get[String]("code").getOrElse("Unknown")
    errors.computeIfAbsent(route + "Error" + code,_ => AtomicLong()).incrementAndGet()
    log.debug(s"id=$correlation route=$route code=$code")
    result

  private def classify(e: Throwable, correlation: Long, route: String): (Status,Json) = e match
    case RuleViolation(code,detail) =>
      GameHttp.status(code) -> ApiError(code,detail).asJson
    case failure: SQLException if Option(failure.getSQLState).exists(s =>
        s.startsWith("08") || Set("55P03","57014","40001","40P01")(s)) || Set(5,6)(failure.getErrorCode) =>
      log.warn(s"id=$correlation route=$route status=503 cause=${Diagnostics.cause(failure)}")
      Status.ServiceUnavailable -> ApiError(ErrorCode.Busy,"Database busy. Retry shortly.").asJson
    case other =>
      log.error(s"id=$correlation route=$route status=500 cause=${Diagnostics.cause(other)}")
      Status.InternalServerError -> ApiError(ErrorCode.Internal,"Unable to complete the action. Reload the career.").asJson

object GameHttp:
  private[system] def status(code: ErrorCode): Status = code match
    case ErrorCode.Unauthorized => Status.Unauthorized
    case ErrorCode.Forbidden => Status.Forbidden
    case ErrorCode.NotFound => Status.NotFound
    case ErrorCode.BadRequest | ErrorCode.InvalidEvidence => Status.BadRequest
    case ErrorCode.Busy | ErrorCode.Unavailable => Status.ServiceUnavailable
    case ErrorCode.Internal => Status.InternalServerError
    case ErrorCode.Conflict | ErrorCode.StaleRevision | ErrorCode.InvalidStage |
        ErrorCode.InsufficientPoints | ErrorCode.Incompatible => Status.Conflict

  /** Single ingress only. Ignore forwarding headers in direct mode. The proxy must replace X-Real-IP. */
  private[system] def clientAddress(peer: Option[IpAddress], trusted: Option[IpAddress],
      addresses: List[String]): IO[String] =
    val direct = peer.map(_.collapseMappedV4)
    trusted match
      case None => IO.pure(direct.fold("unknown")(_.toString))
      case Some(proxy) =>
        val value = addresses match
          case ip :: Nil if direct.contains(proxy.collapseMappedV4) => IpAddress.fromString(ip)
          case _ => None
        RuleViolation.expect(value,ErrorCode.Forbidden,"Expected the configured proxy and one client address.")
          .map(_.collapseMappedV4.toString)
