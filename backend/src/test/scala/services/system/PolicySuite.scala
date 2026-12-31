package services.system

import cats.effect.{Deferred,IO}
import cats.effect.unsafe.implicits.global
import cats.syntax.all.*
import io.circe.Json
import io.circe.syntax.*
import scala.concurrent.duration.*
import services.account.objects.apiTypes.SignInRequest
import services.account.tables.SessionTable.SessionTable
import services.career.CareerFixture
import services.career.objects.apiTypes.CareerCommand
import services.catalog.objects.CourseId
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.routes.{PublicApi,Route}
import services.system.routes.RoutePolicy.*
import services.system.objects.Wire

class PolicySuite extends DatabaseTest:
  test("the 19 explicit policies and two stream records expose no internal command") {
    val groups = Map(Cached -> Set("listprofiles"),PublicRead -> Set("listarchivedprofiles","getcourse"),
      OwnedRead -> Set("listcareers","resumecareer","previewinvitation","racehistory","reviewrace"),
      Exchange -> Set("signin"),EndSession -> Set("signout"),
      Command -> Set("startcareer","begintraining","checkpointtraining","learnskill","retryrace","acceptloss"),
      Staged -> Set("rest","completetraining","startrace"))
    assertEquals(PublicApi.routes.groupBy(_.policy).map((k,v) => k -> v.map(_.name).toSet),groups)
    assertEquals(PublicApi.streams.collect { case Wire.Record(n,_) => n },List("RaceInput","RaceSnapshot"))
    val f = CareerFixture(fresh())
    val n = f.db.metrics("poolWaitCount")
    f.router.handle("listprofiles","",Json.obj()).unsafeRunSync()
    assertEquals(f.db.metrics("poolWaitCount"),n)
    for route <- PublicApi.routes do
      val bad = Json.obj("requestId" -> f.key.asJson,"userId" -> f.user.asJson)
      val err = intercept[RuleViolation](f.router.handle(route.name,f.token,bad).unsafeRunSync())
      assertEquals(err.code,ErrorCode.BadRequest)
    assertEquals(f.db.metrics("poolWaitCount"),n)
  }

  /** Decorate the registered cold calculation in this test only. Check out the sole
    * connection during preparation to exercise a second device and a session expiry.
    */
  private def delayed(f: CareerFixture, work: IO[Unit]) =
    val routes = PublicApi.routes.map { r =>
      if r.name != "rest" then r else
        new Route(r.service,r.message,r.request,r.response,r.policy,json => r.decode(json).map {
          case Route.Invocation.Prepared(freeze) =>
            Route.Invocation.Prepared((user,c) => freeze(user,c).map(calc => work *> calc))
          case _ => throw IllegalStateException("Expected staged rest")
        })
    }
    PublicApi.assemble(f.db,routes,secret = Option.when(f.db.local)("test-only-launch-key")).unsafeRunSync()

  test("cancelled simulation holds no connection and stale results cannot overwrite another device") {
    val f = CareerFixture(fresh(1))
    val v = f.start()
    val q = CareerCommand(v.careerId,v.revision,f.key).asJson
    val paused = Deferred[IO,Unit].unsafeRunSync()
    val resume = Deferred[IO,Unit].unsafeRunSync()
    val router = delayed(f,paused.complete(()).void *> resume.get)
    val program = for
      first <- router.handle("rest",f.token,q).start
      _ <- paused.get
      _ <- first.cancel
      second <- router.handle("rest",f.token,q).attempt.start
      _ <- IO.sleep(30.millis)
      _ <- f.router.handle("rest",f.token,CareerCommand(v.careerId,v.revision,f.key).asJson)
      _ <- resume.complete(())
      reply <- second.joinWithNever
    yield reply
    val stale = program.timeout(5.seconds).unsafeRunSync().swap.toOption.get
    assertEquals(stale.asInstanceOf[RuleViolation].code,ErrorCode.StaleRevision)
    assertEquals(f.resume(v).turn,2)
  }

  test("duplicate during preparation commits once, replays before preflight and rejects changed payload") {
    val f = CareerFixture(fresh(1))
    val v = f.start()
    val q = CareerCommand(v.careerId,v.revision,f.key)
    val concurrent = f.router.handle("rest",f.token,q.asJson)
    val router = delayed(f,concurrent.void)
    val first = router.handle("rest",f.token,q.asJson).unsafeRunSync()
    val retry = delayed(f,IO.raiseError(new Exception("preflight should be skipped")))
    assertEquals(retry.handle("rest",f.token,q.asJson).unsafeRunSync(),first)
    val conflict = retry.handle("rest",f.token,q.copy(expectedRevision = 1).asJson)
    assertEquals(intercept[RuleViolation](conflict.unsafeRunSync()).code,ErrorCode.Conflict)
    assertEquals(f.resume(v).turn,2)
  }

  test("session expiration between phases prevents settlement") {
    val f = CareerFixture(fresh(1))
    val v = f.start()
    val q = CareerCommand(v.careerId,v.revision,f.key)
    val expire = f.db.transaction(c => SessionTable.expire(c,Long.MaxValue))
    val submit = delayed(f,expire).handle("rest",f.token,q.asJson)
    assertEquals(intercept[RuleViolation](submit.unsafeRunSync()).code,ErrorCode.Unauthorized)
    val saved = f.db.read(c => services.career.tables.CareerTable.CareerTable.findOwned(c,f.user,v.careerId))
    assertEquals(saved.unsafeRunSync().get.revision,v.revision)
  }

  test("concurrent hosted registration issues one account and login admission preserves checkpoint and read access") {
    val f = CareerFixture(fresh(1))
    if !f.db.local then
      val request = SignInRequest("same_account","hosted-test-only",true).asJson
      val attempt = f.router.handle("signin","",request).attempt
      val replies = List.fill(2)(attempt).parSequence.unsafeRunSync()
      assertEquals(replies.count(_.isRight),1)
      val v = f.start()
      val a = f.enter(v,CourseId(10301))
      val original = f.db.transaction { c =>
        for
          ok <- RaceAttemptTable.claim(c,v.careerId,a.attemptId,"pressure")
          row <- RaceAttemptTable.find(c,v.careerId,a.attemptId)
        yield
          assert(ok)
          row.get
      }.unsafeRunSync()
      val keepPlaying = f.db.transaction { c =>
        RaceAttemptTable.checkpoint(c,original,1,Vector.empty,"pressure").flatMap { saved =>
          IO(assert(saved)) *> RaceAttemptTable.release(c,v.careerId,a.attemptId,"pressure")
        }
      } *> f.router.handle("listcareers",f.token,Json.obj())
      val burst = List.fill(12)(attempt).parSequence
      val (answers,careers) = (burst,keepPlaying).parTupled.unsafeRunSync()
      assertEquals(f.resume(v).race.get.tick,1)
      assert(careers.asObject.isDefined)
      assertEquals(f.db.metrics("timeouts"),0L)
      assert(answers.exists(_.left.exists {
        case RuleViolation(ErrorCode.Busy,_) => true
        case _ => false
      }))
  }

  test("a single connection admits two queued logins and rejects more before borrowing across routers") {
    val f = CareerFixture(fresh(1))
    if !f.db.local then
      val db = f.db
      val other = PublicApi.router(db,None).unsafeRunSync()
      val request = SignInRequest(f.name,"hosted-test-only",true).asJson
      val login = f.router.handle("signin","",request).attempt
      def queued: IO[Unit] = IO.defer {
        if db.metrics("waiting") == 2 then IO.unit else IO.cede *> queued
      }
      val check = for
        started <- Deferred[IO,Unit]
        release <- Deferred[IO,Unit]
        // Hold the one connection until both login lookups are in Hikari's queue.
        _ <- db.transaction(_ => started.complete(()) *> release.get).background.use { _ =>
          started.get *> List.fill(2)(login).parSequence.background.use { result =>
            for
              _ <- queued
              rejected <- other.handle("signin","",request).attempt
              _ <- IO(assertEquals(rejected.left.toOption.collect {
                case RuleViolation(code,_) => code
              },Some(ErrorCode.Busy)))
              _ <- IO(assertEquals(other.loginMetrics()("loginCapacityRefused"),1L))
              _ <- release.complete(())
              replies <- result.flatMap(_.embedNever)
            yield assert(replies.forall(_.left.exists {
              case RuleViolation(ErrorCode.Conflict,_) => true
              case _ => false
            }))
          }
        }
        _ <- other.handle("listcareers",f.token,Json.obj())
      yield
        assertEquals(db.metrics("timeouts"),0L)
        assertEquals(f.router.loginMetrics()("loginInFlight"),0L)
      check.timeout(5.seconds).unsafeRunSync()
  }

  test("hosted login slots leave a live connection for gameplay and recover on failure and cancellation") {
    val f = CareerFixture(fresh(3))
    if !f.db.local then
      val db = f.db
      def admitted[A](work: IO[A]) =
        db.withLoginSlot(IO.raiseError[A](new AssertionError("expected a login slot")))(work)
      val check = for
        entered <- List.fill(2)(Deferred[IO,Unit]).sequence
        holders = entered.parTraverse_(ready => admitted(db.snapshot(_ => ready.complete(()) *> IO.never[Unit])))
        _ <- holders.background.use { _ =>
          for
            _ <- entered.traverse_(_.get)
            _ <- IO(assertEquals(db.metrics("active"),2L))
            extra <- db.withLoginSlot(IO.pure(false))(IO.pure(true))
            _ <- IO(assert(!extra))
            _ <- f.router.handle("listcareers",f.token,Json.obj())
            _ <- db.transaction(c => IO(assert(!c.isReadOnly)))
          yield ()
        }
        failure = new Exception("cancelled sign-in write")
        result <- admitted(IO.raiseError[Unit](failure)).attempt
        _ <- IO(assertEquals(result,Left(failure)))
        _ <- admitted(admitted(IO.unit))
      yield
        assertEquals(db.metrics("timeouts"),0L)
        assertEquals(db.metrics("active"),0L)
      check.timeout(5.seconds).unsafeRunSync()
  }

  test("malformed decoded logins cost the source but never a snapshot or another player's quota") {
    val db = fresh()
    Schema.initialize(db).unsafeRunSync()
    val router = PublicApi.router(db,None).unsafeRunSync()
    val before = DatabaseFault.count(db)
    def attempt(name: String, secret: String, source: String) =
      router.handle("signin","",SignInRequest(name,secret,true).asJson,source).unsafeRunSync()
    for i <- 1 to 64 do
      val error = intercept[RuleViolation] {
        if i % 2 == 0 then attempt("!","hosted-test-only","one") else attempt("player","short","one")
      }
      assertEquals(error.code,ErrorCode.BadRequest)
    assertEquals(intercept[RuleViolation](attempt("player","hosted-test-only","one")).code,ErrorCode.Busy)
    assertEquals(DatabaseFault.count(db),before)
    assert(attempt(" Player ","hosted-test-only","two").hcursor.get[String]("token").isRight)
  }
