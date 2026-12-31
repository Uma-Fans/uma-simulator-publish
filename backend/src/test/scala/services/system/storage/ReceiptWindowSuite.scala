package services.system

import cats.effect.{Deferred,IO,Ref}
import cats.effect.unsafe.implicits.global
import cats.syntax.all.*
import scala.concurrent.duration.*
import io.circe.Json
import io.circe.syntax.*
import services.account.api.ExpireSessionsMessage
import services.career.CareerFixture
import services.career.api.PruneReceiptsMessage
import services.career.objects.RequestId
import services.career.objects.apiTypes.{CareerCommand,StartCareerRequest}
import services.career.tables.CommandReceiptTable.CommandReceiptTable
import services.career.tables.ReceiptCutoffTable.ReceiptCutoffTable
import services.catalog.objects.ProfileId
import services.system.api.RuleViolation
import services.system.objects.{ErrorCode,Protocol}
import services.system.routes.{PublicApi,Route}
import services.system.tables.Database
import services.system.utils.{Cleanup,Drain}

/** The clock is injected only into command admission. Session expiry still uses real time. */
class ReceiptWindowSuite extends DatabaseTest:
  private def prune(db: Database, now: Long) = Drain.create.flatMap(Server.prune(db,now,_,Cleanup("prune")))
  private val day = 24000
  private val issued = day * Protocol.MillisPerDay
  private val expired = (day + 8L) * Protocol.MillisPerDay
  private def request(id: RequestId) = StartCareerRequest(ProfileId(100101),id).asJson
  private def reject(action: IO[Json], code: ErrorCode): Unit =
    val error = intercept[RuleViolation](action.unsafeRunSync())
    assertEquals(error.code,code)
    if code == ErrorCode.Conflict && error.detail.contains("expired") then assert(error.detail.contains("Reload"))

  test("lost StartCareer response, last UTC millisecond, first closed day, cleanup and clock rollback") {
    val f = CareerFixture(fresh())
    val clock = Ref.of[IO,Long](issued).unsafeRunSync()
    def open = PublicApi.assemble(f.db,PublicApi.routes,clock.get).unsafeRunSync()
    val router = open
    val key = f.keyOn(day)
    def submit(body: Json = request(key)) = router.handle("startcareer",f.token,body)
    val saved = submit().unsafeRunSync()
    val original = request(key)
    assertEquals(submit().unsafeRunSync(),saved)
    reject(submit(original.deepMerge(Json.obj("profileId" -> 100201.asJson))),ErrorCode.Conflict)
    reject(submit(request(f.keyOn(day+1))),ErrorCode.BadRequest)
    reject(router.handle("startcareer","",original),ErrorCode.Unauthorized)
    val suffix = key.value.split("[.]").last
    for invalid <- List(suffix,"0"+key.value,"-1."+suffix,key.value+"0",key.value.dropRight(1),day.toString+".N"+suffix.tail) do
      reject(submit(request(RequestId(invalid))),ErrorCode.BadRequest)
    clock.set(expired-1).unsafeRunSync()
    assertEquals(prune(f.db,expired-1).unsafeRunSync(),0)
    assertEquals(submit().unsafeRunSync(),saved)
    clock.set(expired).unsafeRunSync()
    reject(submit(),ErrorCode.Conflict)
    assertEquals(f.db.snapshot(ReceiptCutoffTable.current).unsafeRunSync(),day+1)
    clock.set(issued).unsafeRunSync()
    reject(submit(),ErrorCode.Conflict)
    assertEquals(prune(f.db,issued).unsafeRunSync(),1)
    assertEquals(f.db.snapshot(c => CommandReceiptTable.find(c,f.user,key)).unsafeRunSync(),None)
    // The session table is reset on a local restart. Authenticate through a fresh router.
    Schema.initialize(f.db).unsafeRunSync()
    val again = open
    val token = if f.db.local then DatabaseFixture.login(f.router,true,"local") else f.token
    reject(again.handle("startcareer",token,original),ErrorCode.Conflict)
    assertEquals(again.handle("listcareers",token,Json.obj()).unsafeRunSync().hcursor
      .get[Vector[Json]]("careers").toOption.get.size,1)
  }

  test("crossing midnight after business work rolls back the new career and its receipt") {
    val f = CareerFixture(fresh())
    val key = f.keyOn(day)
    val clock = Ref.of[IO,Long](expired-1).unsafeRunSync()
    val routes = PublicApi.routes.map { r =>
      if r.name != "startcareer" then r else
        new Route(r.service,r.message,r.request,r.response,r.policy,json => r.decode(json).map {
          case Route.Invocation.Owned(run) =>
            Route.Invocation.Owned(user => c => run(user)(c) <* clock.set(expired))
          case _ => throw IllegalStateException("Expected immediate start")
        })
    }
    val router = PublicApi.assemble(f.db,routes,clock.get).unsafeRunSync()
    reject(router.handle("startcareer",f.token,request(key)),ErrorCode.Conflict)
    assertEquals(clock.get.unsafeRunSync(),expired)
    assertEquals(f.db.snapshot(c => CommandReceiptTable.find(c,f.user,key)).unsafeRunSync(),None)
    assertEquals(f.db.snapshot(ReceiptCutoffTable.current).unsafeRunSync(),day+1)
    assertEquals(f.router.handle("listcareers",f.token,Json.obj()).unsafeRunSync().hcursor
      .get[Vector[Json]]("careers").toOption.get,Vector.empty[Json])
  }

  test("simultaneous submission and pruning cannot create another career or revive the closed key") {
    val f = CareerFixture(fresh())
    val key = f.keyOn(day)
    val router = PublicApi.assemble(f.db,PublicApi.routes,IO.pure(expired-1)).unsafeRunSync()
    val submit = router.handle("startcareer",f.token,request(key))
    val saved = submit.unsafeRunSync()
    val purge = prune(f.db,expired)
    val (replies,removed) = (Vector.fill(5)(submit.attempt).parSequence,purge).parTupled.unsafeRunSync()
    assertEquals(removed,1)
    replies.foreach {
      case Right(r) => assertEquals(r,saved)
      case Left(e: RuleViolation) => assertEquals(e.code,ErrorCode.Conflict)
      case Left(e) => throw e
    }
    reject(submit,ErrorCode.Conflict)
    assertEquals(f.router.handle("listcareers",f.token,Json.obj()).unsafeRunSync().hcursor
      .get[Vector[Json]]("careers").toOption.get.size,1)
  }

  test("a staged command cannot commit after its day closes during preparation") {
    val f = CareerFixture(fresh(1))
    val v = f.start()
    val clock = Ref.of[IO,Long](expired-1).unsafeRunSync()
    val routes = PublicApi.routes.map { r =>
      if r.name != "rest" then r else
        new Route(r.service,r.message,r.request,r.response,r.policy,json => r.decode(json).map {
          case Route.Invocation.Prepared(freeze) =>
            Route.Invocation.Prepared((user,c) => freeze(user,c).map { work =>
              prune(f.db,expired) *> clock.set(issued) *> work
            })
          case _ => throw IllegalStateException("Expected staged rest")
        })
    }
    val router = PublicApi.assemble(f.db,routes,clock.get).unsafeRunSync()
    val cmd = CareerCommand(v.careerId,v.revision,f.keyOn(day))
    reject(router.handle("rest",f.token,cmd.asJson),ErrorCode.Conflict)
    assertEquals(f.resume(v),v)
    assertEquals(f.db.snapshot(c => CommandReceiptTable.find(c,f.user,cmd.requestId)).unsafeRunSync(),None)
  }

  test("maintenance deletes at most 500 dated receipts and preserves the first open day") {
    val f = CareerFixture(fresh())
    val keep = f.keyOn(day+1)
    val keys = Vector.fill(503)(f.keyOn(day)) :+ keep
    f.db.transaction { c =>
      keys.traverse_(key => CommandReceiptTable.store(c,f.user,key,"startcareer","test",Json.obj(),issued))
    }.unsafeRunSync()
    f.db.transaction(c => ReceiptCutoffTable.advance(c,day+1)).unsafeRunSync()
    def batch = f.db.transaction(c => PruneReceiptsMessage(500).plan(c)).unsafeRunSync()
    assertEquals(batch,500)
    assertEquals(batch,3)
    assertEquals(batch,0)
    assert(f.db.snapshot(c => CommandReceiptTable.find(c,f.user,keep)).unsafeRunSync().isDefined)
  }

  test("an interrupted purge closes the day permanently and a slow delete allows new commands") {
    val f = CareerFixture(fresh())
    val old = request(f.keyOn(day))
    val prior = PublicApi.assemble(f.db,PublicApi.routes,IO.pure(issued)).unsafeRunSync()
    val replay = prior.handle("startcareer",f.token,old)
    replay.unsafeRunSync()
    f.db.transaction(c => ReceiptCutoffTable.advance(c,day+1)).unsafeRunSync()
    // Restart with a rolled-back clock before any deletion has happened.
    Schema.initialize(f.db).unsafeRunSync()
    val account = if f.db.local then CareerFixture(f.db) else f
    val router = PublicApi.assemble(f.db,PublicApi.routes,IO.pure(issued)).unsafeRunSync()
    reject(router.handle("startcareer",account.token,old),ErrorCode.Conflict)
    if !f.db.local then
      (for
        deleted <- Deferred[IO,Unit]
        release <- Deferred[IO,Unit]
        fresh <- PublicApi.assemble(f.db,PublicApi.routes,IO.pure(expired))
        pending <- f.db.transaction(c => PruneReceiptsMessage(500).plan(c) <* deleted.complete(()) <* release.get).start
        _ <- (deleted.get *> fresh.handle("startcareer",f.token,request(f.keyOn(day+8)))).timeout(4.seconds)
          .guarantee(release.complete(()).void)
        removed <- pending.joinWithNever
      yield assertEquals(removed,1)).unsafeRunSync()
  }

  test("a bad receipt aborts the batch and a lost start reply cannot create a second career") {
    val f = CareerFixture(fresh())
    val id = f.keyOn(day)
    val old = f.keyOn(day-9)
    val router = PublicApi.assemble(f.db,PublicApi.routes,IO.pure(issued)).unsafeRunSync()
    def submit = router.handle("startcareer",f.token,request(id))
    val saved = submit.unsafeRunSync()
    f.db.transaction(c => CommandReceiptTable.store(c,f.user,old,"startcareer","test",Json.obj(),issued)).unsafeRunSync()
    val cleanup = Cleanup("test")
    def damage(key: RequestId, set: String) = f.db.transaction(c => DatabaseFault.execute(c,
      s"UPDATE command_receipts SET $set WHERE request_id = '${key.value}'")).unsafeRunSync()
    def fails(): Unit =
      val error = intercept[RuleViolation](Drain.create.flatMap(Server.prune(f.db,issued,_,cleanup)).unsafeRunSync())
      assertEquals(error.code,ErrorCode.Incompatible)
      assertEquals(cleanup.metrics("testRows"),0L)
    damage(id,s"issue_day = ${day-8}")
    fails()
    assert(f.db.snapshot(c => CommandReceiptTable.find(c,f.user,old)).unsafeRunSync().isDefined)
    reject(submit,ErrorCode.Incompatible)
    damage(id,s"issue_day = $day")
    damage(old,"format = 2")
    fails()
    assertEquals(cleanup.metrics("testFailures"),2L)
    assertEquals(submit.unsafeRunSync(),saved)
    assertEquals(router.handle("listcareers",f.token,Json.obj()).unsafeRunSync().hcursor
      .get[Vector[Json]]("careers").toOption.get.size,1)
  }

  private def backlog(f: CareerFixture, n: Int): Unit =
    val numbers = s"WITH RECURSIVE seq(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM seq WHERE i<$n)"
    val owner = f.user.value
    f.db.transaction { c =>
      DatabaseFault.execute(c,s"""$numbers INSERT INTO command_receipts(owner_id,request_id,fingerprint,response,issue_day)
        SELECT '$owner','$day.' || substr('00000000000000000000000000000000' || CAST(i AS TEXT),
          length(CAST(i AS TEXT))+1),'batch','{}',$day FROM seq""") *>
      DatabaseFault.execute(c,s"""$numbers INSERT INTO sessions(token_hash,user_id,expires)
        SELECT 'expired-' || CAST(i AS TEXT),'$owner',0 FROM seq""") *>
      DatabaseFault.execute(c,s"""INSERT INTO command_receipts(owner_id,request_id,fingerprint,response)
        VALUES('$owner','legacy','keep','{}')""") *> ReceiptCutoffTable.advance(c,day+1)
    }.unsafeRunSync()

  test("both queues catch up over bounded rounds, keeping valid sessions and undated receipts") {
    val f = CareerFixture(fresh())
    backlog(f,5003)
    for batch <- List((n: Int) => f.db.transaction(c => ExpireSessionsMessage(n).plan(c)),
                      (n: Int) => f.db.transaction(c => PruneReceiptsMessage(n).plan(c))) do
      val cleanup = Cleanup("test")
      def run = Drain.create.flatMap(cleanup.run(_)(batch)).unsafeRunSync()
      val first = run
      assert(first > 0 && first <= 5000 && first % 500 == 0)
      val remaining = Iterator.continually(run).take(11).takeWhile(_ > 0).sum
      assertEquals(remaining,5003-first)
      assertEquals(cleanup.metrics("testRows"),5003L)
      assertEquals(cleanup.metrics("testFull"),10L)
    assert(f.db.snapshot(c => CommandReceiptTable.find(c,f.user,RequestId("legacy"))).unsafeRunSync().isDefined)
    f.router.handle("listcareers",f.token,Json.obj()).unsafeRunSync()
  }

  test("a closing drain or expired time budget stops a full batch from scheduling another") {
    val drain = Drain.create.unsafeRunSync()
    val cleanup = Cleanup("test")
    val one = cleanup.run(drain)(n => drain.shutdown(1.millis).as(n)).unsafeRunSync()
    assertEquals(one,500)
    val slow = Drain.create.flatMap(cleanup.run(_)(n => IO.sleep(1.second).as(n))).unsafeRunSync()
    assertEquals(slow,500)
    assertEquals(cleanup.metrics("testCount"),2L)
  }

  test("PostgreSQL workers skip rows owned by another cleanup transaction") {
    val f = CareerFixture(fresh())
    if !f.db.local then
      backlog(f,1000)
      for batch <- List(ExpireSessionsMessage(500),PruneReceiptsMessage(500)) do
        (for
          taken <- Deferred[IO,Unit]
          release <- Deferred[IO,Unit]
          first <- f.db.transaction(c => batch.plan(c) <* taken.complete(()) <* release.get).start
          second <- (taken.get *> f.db.transaction(c => batch.plan(c))).timeout(4.seconds)
            .guarantee(release.complete(()).void)
          committed <- first.joinWithNever
          left <- f.db.transaction(c => batch.plan(c))
        yield assertEquals((committed,second,left),(500,500,0))).unsafeRunSync()
  }
