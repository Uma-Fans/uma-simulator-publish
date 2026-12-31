package services.system.routes

import cats.effect.IO
import io.circe.{Decoder, Encoder, Json}
import java.sql.Connection
import scala.reflect.ClassTag
import services.account.objects.{Session,UserId}
import services.system.api.{APIMessage, NoRequestMessage, RuleViolation}
import services.system.objects.ErrorCode
import services.account.objects.apiTypes.{SignInRequest,SignInResponse}
import services.system.objects.Wire

/** The decoder consumes only public fields. The router supplies trusted identity separately. */
final class Route private[system] (val service: String, val message: String, val request: Option[Wire], val response: Wire,
    val policy: RoutePolicy, val decode: Json => Either[RuleViolation,Route.Invocation]):
  require(message.endsWith("Message"))
  private val fields = request.toList.flatMap {
    case Wire.Record(_, members) => members
    case _ => throw IllegalArgumentException(s"Expected named request for $message")
  }.toMap
  require(!fields.contains("userId") && !fields.contains("userToken"),
    s"$message must receive trusted identity from the router")
  require(if policy.receipt then fields.get("requestId").contains(Wire.of[String])
    else !fields.contains("requestId"), s"Receipt policy and requestId disagree for $message")
  val name: String = message.stripSuffix("Message").toLowerCase(java.util.Locale.ROOT)

object Route:
  type Call = Connection => IO[Json]
  enum Invocation:
    case Public(run: Call)
    case Owned(run: UserId => Call)
    case Prepared(freeze: (UserId,Connection) => IO[IO[Call]])
    case Account(request: SignInRequest)
    case EndSession(run: Session => Call)

  /** One source for the URL and client folder. Only public API messages may register. */
  private def register[M: ClassTag](in: Option[Wire], out: Wire, policy: RoutePolicy)
      (decode: Json => Either[RuleViolation, Invocation]): Route =
    val message = summon[ClassTag[M]].runtimeClass
    val service = message.getPackageName.split('.').toList match
      case "services" :: domain :: "api" :: Nil => domain
      case _ => throw IllegalArgumentException(s"Unexpected API package for ${message.getName}")
    new Route(service, message.getSimpleName, in, out, policy, decode)

  def cached[R: Encoder : Wire.Format, M <: NoRequestMessage[R]: ClassTag](make: () => M): Route =
    register[M](None, Wire.of[R], RoutePolicy.Cached) { _ =>
      Right(Invocation.Public(c => make().plan(c).map(Encoder[R].apply)))
    }

  def mine[R: Encoder : Wire.Format, M <: NoRequestMessage[R]: ClassTag](make: UserId => M): Route =
    register[M](None, Wire.of[R], RoutePolicy.OwnedRead) { _ =>
      Right(Invocation.Owned(user => c => make(user).plan(c).map(Encoder[R].apply)))
    }

  def endSession[R: Encoder : Wire.Format, M <: NoRequestMessage[R]: ClassTag](make: Session => M): Route =
    register[M](None, Wire.of[R], RoutePolicy.EndSession) { _ =>
      Right(Invocation.EndSession(login => c => make(login).plan(c).map(Encoder[R].apply)))
    }

  def open[Q: Decoder : Wire.Format, R: Encoder : Wire.Format, M <: APIMessage[R]: ClassTag](make: Q => M): Route =
    bind[Q,M](Wire.of[Q], Wire.of[R], RoutePolicy.PublicRead)(q =>
      Invocation.Public(c => make(q).plan(c).map(Encoder[R].apply)))

  def session[Q: Decoder : Wire.Format, R: Encoder : Wire.Format, M <: APIMessage[R]: ClassTag]
      (make: (UserId,Q) => M): Route =
    bind[Q,M](Wire.of[Q], Wire.of[R], RoutePolicy.OwnedRead)(q =>
      Invocation.Owned(user => c => make(user,q).plan(c).map(Encoder[R].apply)))

  def command[Q: Decoder : Wire.Format, R: Encoder : Wire.Format, M <: APIMessage[R]: ClassTag]
      (make: (UserId,Q) => M): Route =
    bind[Q,M](Wire.of[Q], Wire.of[R], RoutePolicy.Command)(q =>
      Invocation.Owned(user => c => make(user,q).plan(c).map(Encoder[R].apply)))

  def staged[Q: Decoder : Wire.Format, R: Encoder : Wire.Format, M <: APIMessage[R]: ClassTag, A]
      (prepare: (UserId,Q) => APIMessage[IO[A]])(make: (UserId,Q,A) => M): Route =
    bind[Q,M](Wire.of[Q], Wire.of[R], RoutePolicy.Staged)(q =>
      Invocation.Prepared((user,c) => prepare(user,q).plan(c).map { work =>
        work.map(a => connection => make(user,q,a).plan(connection).map(Encoder[R].apply))
      }))

  def exchange[M <: APIMessage[SignInResponse]: ClassTag]: Route =
    bind[SignInRequest,M](Wire.of[SignInRequest], Wire.of[SignInResponse], RoutePolicy.Exchange)(Invocation.Account.apply)

  private def bind[Q: Decoder, M: ClassTag](in: Wire, out: Wire, policy: RoutePolicy)
      (invoke: Q => Invocation): Route =
    register[M](Some(in), out, policy) { json =>
      json.as[Q].left.map(_ => RuleViolation(ErrorCode.BadRequest, "Invalid request fields.")).map(invoke)
    }
