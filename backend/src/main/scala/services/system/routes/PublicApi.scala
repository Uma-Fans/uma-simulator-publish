package services.system.routes

import cats.effect.IO
import cats.effect.std.Semaphore
import cats.syntax.all.*
import io.circe.Json
import java.sql.Connection
import services.account.api.{RequireSessionMessage,ResolveSessionMessage}
import services.account.objects.{Session,UserId}
import services.account.routes.AccountRoutes
import services.account.tables.AccountTable.AccountTable
import services.career.objects.RequestId
import services.career.tables.CommandReceiptTable.CommandReceiptTable
import services.career.tables.ReceiptCutoffTable.ReceiptCutoffTable
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.tables.Database
import services.catalog.routes.CatalogRoutes
import services.career.routes.CareerRoutes
import services.npc.routes.NpcRoutes
import services.skills.routes.SkillsRoutes
import services.training.routes.TrainingRoutes
import services.race.routes.RaceRoutes
import services.system.objects.Wire

object PublicApi:
  val routes: List[Route] =
    AccountRoutes.apiMessages ++ CatalogRoutes.apiMessages ++
      CareerRoutes.apiMessages ++ NpcRoutes.apiMessages ++ SkillsRoutes.apiMessages ++
      TrainingRoutes.apiMessages ++ RaceRoutes.apiMessages

  val byName: Map[String, Route] = routes.map(r => r.name -> r).toMap
  require(byName.size == routes.size, "Duplicate public API route")
  val error: Wire = Wire.of[services.system.objects.apiTypes.ApiError]
  val streams: List[Wire] = RaceRoutes.streams
  def binding(db: Database, live: Int = 32, replays: Int = 8): StreamBinding =
    RaceRoutes.binding(db,live,replays)

  private object Access extends CommandAccess:
    def resolve(c: Connection, token: String): IO[Session] = ResolveSessionMessage(token).plan(c)
    def lock(c: Connection, session: Session): IO[Unit] =
      for
        found <- AccountTable.lockCommands(c,session.userId)
        _ <- RuleViolation.check(found,ErrorCode.Unauthorized,"Sign in again.")
        _ <- RequireSessionMessage(session,protectWrite = true).plan(c)
      yield ()
    def firstOpen(c: Connection): IO[Int] = ReceiptCutoffTable.current(c)
    def advance(c: Connection, first: Int): IO[Unit] = ReceiptCutoffTable.advance(c,first)
    def hold(c: Connection): IO[Int] = ReceiptCutoffTable.holdForCommand(c)
    def lookup(c: Connection, owner: UserId, key: RequestId, fingerprint: String): IO[Option[Json]] =
      CommandReceiptTable.find(c,owner,key).flatMap(_.traverse { (prior,response) =>
        RuleViolation.check(prior == fingerprint,ErrorCode.Conflict,"Request ID reused for different input.").as(response)
      })
    def record(c: Connection, owner: UserId, key: RequestId, name: String, fingerprint: String,
        result: Json, createdMs: Long): IO[Unit] =
      CommandReceiptTable.store(c,owner,key,name,fingerprint,result,createdMs)

  def router(db: Database, secret: Option[String]): IO[APIMessageRouter] =
    assemble(db,routes,secret = secret)

  private[system] def assemble(db: Database, registrations: List[Route],
      nowMillis: IO[Long] = IO.realTime.map(_.toMillis),secret: Option[String] = None): IO[APIMessageRouter] =
    val cached = registrations.filter(_.policy == RoutePolicy.Cached)
    for
      login <- AccountRoutes.login(db,secret)
      replies <- db.snapshot { c =>
        cached.traverse { route =>
          IO.fromEither(route.decode(Json.obj())).flatMap {
            case Route.Invocation.Public(run) => run(c).map(route.name -> _)
            case _ => IO.raiseError(new IllegalStateException("Only public reads can be precomputed"))
          }
        }
      }
      permits <- Semaphore[IO](math.max(1,math.min(4,Runtime.getRuntime.availableProcessors() / 2)).toLong)
    yield new APIMessageRouter(db,registrations.map(r => r.name -> r).toMap,Access,replies.toMap,permits,nowMillis,login)
