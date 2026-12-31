package services.race

import cats.effect.{Deferred,IO}
import cats.effect.unsafe.implicits.global
import fs2.Stream
import io.circe.Json
import io.circe.syntax.*
import scala.concurrent.duration.*
import services.account.api.ResolveSessionMessage
import services.account.objects.Session
import services.account.objects.apiTypes.{SignInRequest,SignInResponse}
import services.career.CareerFixture
import services.career.objects.apiTypes.StartCareerRequest
import services.catalog.objects.{CourseId,ProfileId}
import services.race.utils.LiveRace
import services.race.routes.RaceRoutes
import services.system.{DatabaseFixture,DatabaseTest}
import services.system.api.RuleViolation
import services.system.objects.{ErrorCode,Protocol}

class SessionLifecycleSuite extends DatabaseTest:
  private def denied[A](action: IO[A], code: ErrorCode = ErrorCode.Unauthorized): Unit =
    assertEquals(intercept[RuleViolation](action.unsafeRunSync()).code,code)

  private def another(f: CareerFixture): SignInResponse =
    val login = SignInRequest(f.name,"hosted-test-only",false)
    f.call[SignInResponse]("signin",login.asJson)

  test("sign-out takes no identity fields and invalidates exactly one authenticated login") {
    val f = CareerFixture(fresh(),hostedAccount = true)
    val b = another(f)
    assertNotEquals(b.token,f.token)
    assertEquals(b.protocol,3)
    assertEquals(b.issueDay,Protocol.utcDay(b.expires-Protocol.MillisPerDay))
    assertEquals(b.issueDay * Protocol.MillisPerDay + Protocol.MillisPerDay - b.dayRemainingMs,
      b.expires-Protocol.MillisPerDay)
    val otherOwner = DatabaseFixture.login(f.router,false,"different-owner")
    def logout(body: Json) = f.router.handle("signout",f.token,body)
    for key <- List("userId","token","session","handle","requestId") do
      denied(logout(Json.obj(key -> b.token.asJson)),ErrorCode.BadRequest)
    denied(f.router.handle("signout","",Json.obj()))
    val cmd = StartCareerRequest(ProfileId(100101),f.key).asJson
    def start(token: String) = f.router.handle("startcareer",token,cmd)
    val original = start(f.token).unsafeRunSync()
    assertNotEquals(start(otherOwner).unsafeRunSync(),original)
    assertEquals(logout(Json.obj()).unsafeRunSync(),Json.obj("signedOut" -> true.asJson))
    denied(logout(Json.obj()))
    denied(start(f.token))
    denied(f.router.handle("listcareers",f.token,Json.obj()))
    assertEquals(start(b.token).unsafeRunSync(),original)
  }

  test("revocation ends an active controller and a slow replay, even without another input") {
    val f = CareerFixture(fresh(),hostedAccount = true)
    val career = f.start()
    val race = f.enter(career,CourseId(10301))
    val b = another(f)
    def session(token: String) = f.db.snapshot(c => ResolveSessionMessage(token).plan(c)).unsafeRunSync()
    val first = session(f.token)
    val second = session(b.token)
    def stream(login: Session, replay: Boolean, interval: FiniteDuration) =
      LiveRace(f.db,login,career.careerId,race.attemptId,race.pathVersion,replay,interval).run(Stream.never[IO])
    def revoke(token: String, login: Session, watch: Boolean): Unit =
      // A slow replay cannot use frame count as a proxy for elapsed wall time.
      val rate = if watch then 8.seconds else 20.millis
      val active = stream(login,watch,rate).evalTap { frame =>
        IO.whenA(frame.tick == 0)(f.router.handle("signout",token,Json.obj()).void)
      }
      denied(active.compile.drain.timeout(4.seconds))
      denied(stream(login,watch,rate).take(1).compile.drain)
    revoke(f.token,first,false)
    val frames = stream(second,false,500.micros).compile.toVector.unsafeRunSync()
    assertEquals(frames.head.tick,0)
    assert(frames.last.finished)
    revoke(b.token,second,true)
    val third = another(f)
    val replay = stream(session(third.token),true,500.micros).compile.lastOrError.unsafeRunSync()
    assertEquals(replay,frames.last)
  }

  test("local sign-out cannot revoke a launch session") {
    val f = CareerFixture(fresh())
    if f.db.local then
      denied(f.router.handle("signout",f.token,Json.obj()),ErrorCode.Forbidden)
      assertEquals(f.start().runners.size,37)
  }

  test("stream ownership spans devices, replay capacity is independent, no permit before upgrade") {
    val f = CareerFixture(fresh(),hostedAccount = true)
    val v = f.start()
    val old = f.enter(v,CourseId(10301))
    val login = f.db.snapshot(c => ResolveSessionMessage(f.token).plan(c)).unsafeRunSync()
    LiveRace(f.db,login,v.careerId,old.attemptId,old.pathVersion,false,500.micros)
      .run(Stream.never[IO]).compile.drain.unsafeRunSync()
    val now = f.start()
    val race = f.enter(now,CourseId(10301))
    val second = another(f)
    val streams = RaceRoutes.binding(f.db,2,3)
    def replay(token: String) =
      streams.open(token,v.careerId.value,old.attemptId.value,old.pathVersion,true).unsafeRunSync()
    val first = replay(f.token)
    val other = replay(second.token)
    val live = streams.open(second.token,now.careerId.value,race.attemptId.value,race.pathVersion,false).unsafeRunSync()
    assertEquals(streams.metrics("replayStreams"),0L)
    def hold(pipe: Stream[IO,Json] => Stream[IO,Json]) =
      val entered = Deferred[IO,Unit].unsafeRunSync()
      val job = pipe(Stream.never[IO]).evalMap(_ => entered.complete(()).void *> IO.never[Unit]).compile.drain
      job.background.evalTap(_ => entered.get)
    val watch = first(Stream.never[IO]).take(1).compile.drain
    val exercise = hold(first).flatMap(_ => hold(other)).use { _ =>
      watch.attempt.flatMap { rejected =>
        IO(assert(rejected.left.exists { case RuleViolation(ErrorCode.Busy,_) => true; case _ => false })) *>
          live(Stream.never[IO]).take(1).compile.drain
      }
    }
    (exercise *> watch).timeout(6.seconds).unsafeRunSync()
    assertEquals(streams.metrics("replayRefused"),1L)
    assertEquals(streams.metrics("liveStreams") + streams.metrics("replayStreams"),0L)
  }
