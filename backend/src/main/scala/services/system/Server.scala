package services.system

import cats.effect.{IO, IOApp, Resource}
import com.comcast.ip4s.{Host, IpAddress, Port}
import java.nio.charset.StandardCharsets.UTF_8
import java.nio.file.Path
import java.util.Base64
import org.http4s.ember.server.EmberServerBuilder
import scala.concurrent.duration.*
import services.account.api.ExpireSessionsMessage
import services.catalog.api.ReadVenuesMessage
import services.career.api.PruneReceiptsMessage
import services.career.tables.ReceiptCutoffTable.ReceiptCutoffTable
import services.system.objects.Protocol
import services.race.api.ValidateRaceRulesMessage
import services.system.routes.{GameHttp,PublicApi}
import services.system.tables.Database
import services.system.utils.{Cleanup,ControlMessages,Diagnostics,Drain,LocalLaunch}

/** The same service composition is used by the private loopback child and a hosted deployment. */
object Server extends IOApp:
  private val log = org.slf4j.LoggerFactory.getLogger(getClass)
  def run(args: List[String]): IO[cats.effect.ExitCode] =
    IO.defer(start(args)).handleErrorWith {
      case e: Schema.Incompatible => IO(log.error(s"${e.getMessage} cause=${Diagnostics.cause(e)}")).as(cats.effect.ExitCode.Error)
      case e => IO(log.error(s"Startup or shutdown failed cause=${Diagnostics.cause(e)}")).as(cats.effect.ExitCode.Error)
    }

  private def start(args: List[String]): IO[cats.effect.ExitCode] =
    val launch = args match
      case "--local" :: "--dir64" :: encoded :: "--instance" :: instance :: "--parent" :: parent :: Nil =>
        // The Windows Java launcher may replace non-ASCII command-line characters before main.
        val directory = Path.of(String(Base64.getDecoder.decode(encoded),UTF_8)).toAbsolutePath.normalize()
        require(instance.matches("[0-9a-f]{32}") && parent.toLong > 0)
        val path = directory.resolve("careers.sqlite")
        val ready = directory.resolve(s"launch-$instance.json")
        LocalLaunch.exclusive(path).use { _ =>
          LocalLaunch.secret.flatMap { key =>
            resource(Database.sqlite(path),Some(key),"127.0.0.1",0).use { port =>
              LocalLaunch.waitForClient(ready,parent.toLong,port,key)
            }.onError { case e: Schema.Incompatible => LocalLaunch.incompatible(ready,e.getMessage) }
          }
        }
      case "--hosted" :: Nil =>
        val db = Database.postgres(sys.env("TRACEN_PG_URL"),sys.env("TRACEN_PG_USER"),sys.env("TRACEN_PG_PASSWORD"),
          sys.env.getOrElse("TRACEN_POOL_SIZE","8").toInt)
        val bind = sys.env.getOrElse("TRACEN_BIND","127.0.0.1")
        val port = sys.env.getOrElse("TRACEN_PORT","8080").toInt
        db.flatMap(pool => resource(pool,None,bind,port)).use(p => IO(log.info(s"Tracen ready on $bind port $p")) *> IO.never)
      case _ => IO.raiseError(new IllegalArgumentException(
        "Expected --local --dir64 BASE64_UTF8 --instance HEX --parent PID or --hosted"))
    launch.as(cats.effect.ExitCode.Success)

  private[system] def resource(db: Database, key: Option[String], host: String, port: Int): Resource[IO,Int] =
    require(db.local == key.isDefined && (!db.local || host == "127.0.0.1"))
    for
      _ <- Resource.eval(Schema.initialize(db) *> db.read(c => ReadVenuesMessage().plan(c) *> ValidateRaceRulesMessage().plan(c)))
      router <- Resource.eval(PublicApi.router(db,key))
      diagnostics = host == "127.0.0.1" && sys.env.get("TRACEN_DIAGNOSTICS").contains("true")
      proxy = Option.unless(db.local)(sys.env.get("TRACEN_TRUSTED_PROXY")).flatten.map(ip =>
        IpAddress.fromString(ip).getOrElse(throw IllegalArgumentException("Invalid TRACEN_TRUSTED_PROXY")))
      streams = if db.local then PublicApi.binding(db) else PublicApi.binding(db,
        sys.env.getOrElse("TRACEN_LIVE_LIMIT","32").toInt,sys.env.getOrElse("TRACEN_REPLAY_LIMIT","8").toInt)
      drain <- Resource.eval(Drain.create)
      app = GameHttp(db,router,streams,diagnostics,drain,proxy)
      budget = if db.local then 8.seconds else sys.env.getOrElse("TRACEN_DRAIN_SECONDS","20").toInt.seconds
      _ <- Resource.eval(IO(require(budget > Duration.Zero && budget <= 5.minutes,"Invalid drain timeout")))
      server <- EmberServerBuilder.default[IO]
        .withHost(Host.fromString(host).getOrElse(throw new IllegalArgumentException("Invalid bind address")))
        .withPort(Port.fromInt(port).getOrElse(throw new IllegalArgumentException("Invalid port")))
        .withShutdownTimeout(3.seconds)
        .withMaxWebSocketMessageSize(ControlMessages.MaxBytes)
        .withHttpWebSocketApp(app.app)
        .build
      // Resource finalizers run in reverse. Drain first, cancel the sleeping worker, then stop Ember.
      _ <- maintenance(db,app).foreverM.background
      _ <- Resource.onFinalize(app.drain.shutdown(budget).timed.flatMap { (elapsed,complete) =>
        IO(if complete then log.info(s"Drain complete durationMs=${elapsed.toMillis}")
           else log.warn(s"Drain deadline reached durationMs=${elapsed.toMillis}"))
      })
    yield server.address.getPort

  private[system] def prune(db: Database, now: Long, drain: Drain, cleanup: Cleanup): IO[Int] =
    drain.maintenance(db.transaction(c => ReceiptCutoffTable.advance(c,Protocol.firstOpenDay(now)))).flatMap {
      case None => IO.pure(0)
      case Some(_) => cleanup.run(drain)(n => db.transaction(c => PruneReceiptsMessage(n).plan(c)))
    }

  private def maintenance(db: Database, app: GameHttp): IO[Unit] =
    def logFailure(cause: Throwable) = IO(log.warn(s"Maintenance deferred cause=${Diagnostics.cause(cause)}"))
    val sessions = app.expiry.run(app.drain)(n => db.transaction(c => ExpireSessionsMessage(n).plan(c)))
    val receipts = IO.realTime.flatMap(now => prune(db,now.toMillis,app.drain,app.pruning))
    sessions.void.handleErrorWith(logFailure) *> receipts.void.handleErrorWith(logFailure) *> IO.sleep(1.minute)
