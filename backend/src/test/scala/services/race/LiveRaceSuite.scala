package services.race

import cats.effect.IO
import cats.effect.unsafe.implicits.global
import fs2.Stream
import io.circe.Json
import io.circe.syntax.*
import scala.concurrent.duration.*
import services.account.api.ResolveSessionMessage
import services.career.CareerFixture
import services.career.objects.CareerStatus
import services.career.objects.apiTypes.CareerRequest
import services.catalog.objects.CourseId
import services.race.objects.*
import services.race.objects.apiTypes.ReviewList
import services.race.api.FinishRaceMessage
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.race.utils.{CheckpointMetrics, LiveRace, RaceEngine, RaceTrace, RaceWriter, TickInputs}
import services.system.DatabaseFault
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

class LiveRaceSuite extends services.system.DatabaseTest:
  test("campus coalesces repeated taps to one tick and cancels stale, redirected and held presses") {
    val idle = RaceState(12,-1,RunnerIntent(1,0,0),Vector.empty,true)
    val push = RaceInput(0,1,0,1)
    val coast = RaceInput(1,.8,0,0)
    val pressed = TickInputs().offer(push,true)
    val tap = pressed.offer(coast,true)
    assertEquals(pressed.offer(coast,false).consume(idle),(TickInputs(),Some(coast)))
    assertEquals(tap.consume(idle.copy(accepted = 0)),(TickInputs(),Some(coast)))
    assertEquals(tap.consume(idle.copy(control = RunnerIntent(1,0,1))),(TickInputs(),Some(coast)))
    val newer = push.copy(sequence = 2)
    val release = coast.copy(sequence = 3,steering = .005)
    val (tail,first) = tap.offer(newer,true).offer(release,true).offer(coast,true).consume(idle)
    assertEquals(first,Some(newer))
    assertEquals(tail.consume(idle.copy(accepted = 2)),(TickInputs(),Some(release)))
    val engine = TacticalFixture.solo(10301,version = RaceSetup.Campus)
    val rolling = engine.replay(Vector(AppliedInput(0,TacticalFixture.forward(0))),90)
    val (next,pulse) = tap.offer(newer,true).offer(release,true).consume(rolling)
    val paid = engine.advance(rolling,pulse)
    val steady = engine.advance(rolling,None)
    assert(paid.field.head.speed > steady.field.head.speed)
    assert(paid.field.head.hp < steady.field.head.hp)
    assertEquals(next.consume(paid),(TickInputs(),Some(release)))
    for cancel <- Vector(RaceInput(4,0,0,0),RaceInput(4,0,1,0),RaceInput(4,-1,0,0)) do
      assertEquals(tap.offer(cancel,true).consume(idle),(TickInputs(),Some(cancel)))
      assertEquals(tail.offer(cancel,true).consume(idle),(TickInputs(),Some(cancel)))
    assertEquals(TickInputs().offer(push.copy(pace = 0),true).offer(coast,true).consume(idle),
      (TickInputs(),Some(coast)))
  }

  test("one sub-tick throttle tap and its release are acknowledged and replayed at their actual ticks") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val a = f.enter(v,CourseId(10301))
    val session = f.db.read(c => ResolveSessionMessage(f.token).plan(c)).unsafeRunSync()
    val live = LiveRace(f.db,session,v.careerId,a.attemptId,a.pathVersion,false,manualInput = true)
    val push = RaceInput(0,1,0,1)
    val coast = RaceInput(1,1,0,0)
    val inputs = Stream.emit(push).covary[IO] ++ Stream.sleep_[IO](25.millis) ++
      Stream.emit(coast) ++ Stream.never[IO]
    val frames = live.run(inputs).takeThrough(_.tick < 4).compile.toVector.timeout(3.seconds).unsafeRunSync()
    val saved = f.db.snapshot(c => RaceAttemptTable.find(c,v.careerId,a.attemptId)).unsafeRunSync().get
    assertEquals(saved.setup.physicsVersion, Some(RaceSetup.Formation))
    assertEquals(saved.inputs,Vector(AppliedInput(0,push),AppliedInput(1,coast)))
    val engine = RaceEngine(saved.setup,FieldFixture.data,FieldFixture.geometry(10301))
    frames.foreach { frame =>
      val log = saved.inputs.takeWhile(_.tick < frame.tick)
      assertEquals(frame.accepted,log.lastOption.fold(-1)(_.input.sequence))
      assertEquals(frame,engine.snapshot(engine.replay(log,frame.tick)))
    }
  }

  test("a v6 brake replaces a pending push and a tilted short brake is replayable") {
    val neutral = RaceState(30,-1,RunnerIntent(1,0,0),Vector.empty,true)
    val press = RaceInput(1,.6,.8,1)
    val coast = RaceInput(2,.6,.8,0)
    val brake = RaceInput(3,.48,.64,0)
    val release = RaceInput(4,.6,.8,0)
    val queued = TickInputs().offer(press,true,true).offer(coast,true,true)
    assertEquals(queued.consume(neutral)._2,Some(press))
    val slower = queued.offer(brake,true,true)
    assertEquals(slower.consume(neutral),(TickInputs(),Some(brake)))
    val short = slower.offer(release,true,true)
    val (pending,pulse) = short.consume(neutral)
    assertEquals(pulse,Some(brake))
    val held = neutral.copy(accepted=3,control=RunnerIntent(.48,.64,0))
    assertEquals(pending.consume(held),(TickInputs(),Some(release)))
    assertEquals(short.consume(held),(TickInputs(),Some(release)))
    val zero = RaceInput(5,0,0,0)
    assertEquals(short.offer(zero,true,true).consume(neutral),(TickInputs(),Some(zero)))
  }

  test("a delayed SQLite checkpoint leaves the race clock independent") {
    if !sys.env.contains("TRACEN_TEST_PG_URL") then
      val f = CareerFixture(fresh())
      val v = f.start()
      val a = f.enter(v,CourseId(10301))
      val session = f.db.read(c => ResolveSessionMessage(f.token).plan(c)).unsafeRunSync()
      val metrics = CheckpointMetrics()
      val live = LiveRace(f.db,session,v.careerId,a.attemptId,a.pathVersion,false,metrics=metrics)
      val progress = for
        started <- cats.effect.Deferred[IO,Unit]
        release <- cats.effect.Deferred[IO,Unit]
        // Hold a real IMMEDIATE transaction across the first scheduled write.
        blocker = started.get *> f.db.transaction(_ => release.get)
        ticks <- live.run(Stream.never[IO]).evalTap { frame =>
          if frame.tick == 0 then started.complete(()).void
          else if frame.tick >= 15 then release.complete(()).void else IO.unit
        }.takeThrough(_.tick < 19).evalMap(frame => IO.monotonic.map(frame.tick -> _))
          .concurrently(Stream.exec(blocker)).compile.toVector
      yield ticks
      val samples = progress.timeout(6.seconds).unsafeRunSync()
      val gaps = samples.map(_._2.toMillis).sliding(2).map(v => v.last - v.head).toList.sorted
      println(s"SQLite blocked writer snapshots=${samples.size}, median=${gaps(gaps.size/2)} ms, max=${gaps.last} ms")
      assert(samples.last._1 >= 19 && samples.exists(p => p._1 >= 8 && p._1 < 15))
      assert(metrics.report("checkpoints") > 0)
  }

  test("green allows a delayed movement packet to drive tick zero without spending race time") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val a = f.enter(v, CourseId(10301))
    val session = f.db.read(c => ResolveSessionMessage(f.token).plan(c)).unsafeRunSync()
    val live = LiveRace(f.db,session,v.careerId,a.attemptId,a.pathVersion,false,10.millis,manualInput = true)
    val held = RaceInput(2,1,0,0)
    // A stale direction behind a newer neutral key state must not release the field.
    val inputs = Stream.emits(Vector(RaceInput(1,0,0,0),RaceInput(0,-1,0,0))).covary[IO] ++
      Stream.sleep_[IO](120.millis) ++ Stream.emit(held) ++ Stream.never[IO]
    val frames = live.run(inputs).takeThrough(_.tick < 6).compile.toVector.timeout(3.seconds).unsafeRunSync()
    assertEquals(frames.head.tick,0)
    assert(frames.head.field.forall(r => r.speed == 0 && r.metres == 0))
    assert(frames(1).accepted == held.sequence)
    val saved = f.db.snapshot(c => RaceAttemptTable.find(c,v.careerId,a.attemptId)).unsafeRunSync().get
    assertEquals(saved.inputs.head,AppliedInput(0,held))
    val engine = RaceEngine(saved.setup,FieldFixture.data,FieldFixture.geometry(10301))
    assertEquals(frames.last,engine.snapshot(engine.replay(saved.inputs,frames.last.tick)))
  }

  test("the start window closes without a direction and right mouse alone never moves the player") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val a = f.enter(v, CourseId(10301))
    val session = f.db.read(c => ResolveSessionMessage(f.token).plan(c)).unsafeRunSync()
    val live = LiveRace(f.db,session,v.careerId,a.attemptId,a.pathVersion,false,10.millis,manualInput = true)
    val inputs = Stream.emit(RaceInput(0,0,0,1)).covary[IO] ++ Stream.never[IO]
    val last = live.run(inputs).takeThrough(_.tick < 6).compile.lastOrError.timeout(3.seconds).unsafeRunSync()
    assert(last.field.filterNot(_.runnerId == v.trainee).forall(_.metres > 0))
    val runner = last.field.find(_.runnerId == v.trainee).get
    assertEquals(runner.metres,0.0)
    assertEquals(runner.hp,runner.maxHp)
  }

  test("a lost key release stops a manual runner and persists a neutral input") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val race = f.enter(v,CourseId(10301))
    val session = f.db.read(c => ResolveSessionMessage(f.token).plan(c)).unsafeRunSync()
    val stream = LiveRace(f.db,session,v.careerId,race.attemptId,race.pathVersion,false,3.millis,manualInput = true)
    val input = Stream.emit(RaceInput(0,1,0,1)).covary[IO] ++ Stream.never[IO]
    val frames = stream.run(input).takeThrough(_.tick < 24).compile.toVector.unsafeRunSync()
    val runner = frames.map(_.field.find(_.runnerId == v.trainee).get)
    assert(runner.exists(_.speed > 0))
    assertEquals(runner.last.speed,0.0)
    assertEquals(runner.last.metres,runner(runner.size - 2).metres)
    val saved = f.db.snapshot(c => RaceAttemptTable.find(c,v.careerId,race.attemptId)).unsafeRunSync().get
    assertEquals(saved.inputs.last.tick - saved.inputs.head.tick,9)
    assertEquals(saved.inputs.last.input,RaceInput(1,0,0,0))
    assertEquals(saved.inputs.last.hardStop,Some(true))
    assertEquals(runner(10).metres,runner(9).metres)
    val engine = RaceEngine(saved.setup,FieldFixture.data,FieldFixture.geometry(10301))
    assertEquals(engine.snapshot(engine.replay(saved.inputs,frames.last.tick)),frames.last)
  }

  test("single control lease, interruption, changed sequence, terminal settlement and read-only replay") {
    val f = CareerFixture(fresh())
    val v = f.start()
    val view = f.enter(v,CourseId(10301))
    val session = f.db.read(c => ResolveSessionMessage(f.token).plan(c)).unsafeRunSync()
    def live(replay: Boolean = false, version: String = view.pathVersion) =
      LiveRace(f.db,session,v.careerId,view.attemptId,version,replay,200.micros)
    val different = live(version = "other").run(Stream.never[IO]).take(1).compile.drain
    assertEquals(intercept[RuleViolation](different.unsafeRunSync()).code,ErrorCode.Incompatible)
    val duplicate = live().run(Stream.never[IO]).take(1).compile.drain
    val trace = Stream.emits(Vector(RaceInput(2,1,.7,.3),RaceInput(1,-1,-1,0))).covary[IO] ++ Stream.never[IO]
    val first = live().run(trace).evalTap { frame =>
      if frame.tick == 0 then duplicate.attempt.map { value =>
        assertEquals(value.swap.toOption.collect { case v: RuleViolation => v.code },Some(ErrorCode.Busy))
      } else IO.unit
    }.take(12).compile.toVector.unsafeRunSync()
    assertEquals(first.last.accepted,2)
    val reconnect = f.resume(v)
    assertEquals(reconnect.status,CareerStatus.Racing)
    assertEquals(reconnect.retries,v.retries)
    val continued = live().run(Stream.emit(RaceInput(3,.5,-1,1)).covary[IO] ++ Stream.never[IO])
      .compile.toVector.unsafeRunSync()
    assertEquals(continued.head.tick,reconnect.race.get.tick)
    assertEquals(continued.head.accepted,2)
    assertEquals(continued.last.accepted,3)
    assert(continued.last.finished)
    val after = f.resume(v)
    assertEquals(after.turn,2)
    assertEquals(after.latest.get.actions.size,37)
    val history = f.call[ReviewList]("racehistory",CareerRequest(v.careerId).asJson)
    assertEquals(history.attempts.size,1)
    val end = live(true).run(Stream.never[IO]).compile.lastOrError.unsafeRunSync()
    assertEquals(end,continued.last)
    assertEquals(f.resume(v),after)
    assert(!RaceTrace.valid(RaceInput(0,Double.NaN,0,0)))
    assert(!RaceTrace.valid(RaceInput(1,0,2,0)))
    assert(!RaceTrace.valid(RaceInput(2,0,0,-1)))
  }

  private final class Terminal(hosted: Boolean = false, stopped: Boolean = false):
    val f = CareerFixture(fresh(),hosted)
    val start = f.start()
    val view = f.enter(start,CourseId(10301))
    val current = f.resume(start)
    val session = f.db.read(c => ResolveSessionMessage(f.token).plan(c)).unsafeRunSync()
    def read = f.db.snapshot(c => RaceAttemptTable.find(c,start.careerId,view.attemptId)).map(_.get)
    val original = read.unsafeRunSync()
    val engine = RaceEngine(original.setup,FieldFixture.data,FieldFixture.geometry(view.courseId.value))
    val trace = Vector(AppliedInput(0, RaceInput(0,1,0,1))) ++
      Option.when(stopped)(AppliedInput(15, RaceInput(1,0,0,0)))
    val end = engine.replay(trace)
    val result = engine.result(end)
    val frozen = original.copy(tick = end.tick,inputs = trace)
    def save(tick: Int, release: Boolean = true): Unit =
      f.db.transaction { c =>
        for
          claimed <- RaceAttemptTable.claim(c,start.careerId,view.attemptId,"first")
          saved <- RaceAttemptTable.checkpoint(c,original,tick,trace,"first")
          _ <- if release then RaceAttemptTable.release(c,start.careerId,view.attemptId,"first") else IO.unit
        yield require(claimed && saved)
      }.unsafeRunSync()
    def stream = LiveRace(f.db,session,start.careerId,view.attemptId,view.pathVersion,false,1.millis)
      .run(Stream.never[IO])

  test("revocation between the terminal checkpoint and settlement preserves the durable finish for another login") {
    val t = Terminal(hosted = true)
    import t.*
    save(end.tick,release = false)
    f.router.handle("signout",f.token,Json.obj()).unsafeRunSync()
    val denied = intercept[RuleViolation] {
      f.db.transaction(c => FinishRaceMessage(session,current.revision,"first",frozen,result).plan(c)).unsafeRunSync()
    }
    assertEquals(denied.code,ErrorCode.Unauthorized)
    assertEquals(read.unsafeRunSync(),frozen)
    f.db.transaction(c => RaceAttemptTable.release(c,start.careerId,view.attemptId,"first")).unsafeRunSync()
    val next = f.db.transaction(c => services.account.SessionFixture.issue(c,f.user)).unsafeRunSync()
    val finalFrame = LiveRace(f.db,next,start.careerId,view.attemptId,view.pathVersion,false)
      .run(Stream.never[IO]).compile.onlyOrError.unsafeRunSync()
    assert(finalFrame.finished)
    assertEquals(read.unsafeRunSync().result,Some(result))
  }

  for (table,change,predicate,persisted) <- List(
      ("race_attempts","UPDATE OF tick","NEW.tick > OLD.tick",false),
      ("race_attempts","UPDATE OF status","NEW.status = 'Finished'",true),
      ("careers","UPDATE OF revision","NEW.revision > OLD.revision",true)) do
    test(s"recover precisely after an interrupted $table $change without an early final frame") {
      // A stopped runner makes the final tick independent of finish order.
      // Reconnecting one tick before the deadline requires no new key press.
      val t = Terminal(stopped = true)
      import t.*
      save(end.tick - 1)
      val before = f.resume(start)
      def fail(): Unit =
        val seen = stream.attempt.compile.toVector.unsafeRunSync()
        assert(seen.last.isLeft)
        assert(!seen.flatMap(_.toOption).exists(_.finished))
      DatabaseFault.during(f.db,table,change,predicate) {
        fail()
        if persisted then fail() // reconnect to a frozen finish while settlement is still blocked
      }
      val pending = read.unsafeRunSync()
      assertEquals(pending,if persisted then frozen else frozen.copy(tick = end.tick - 1))
      assertEquals(f.resume(start).copy(race = before.race),before)
      val frames = stream.compile.toVector.unsafeRunSync()
      if persisted then assertEquals(frames.size,1)
      assertEquals(frames.last,engine.snapshot(end))
      assertEquals(read.unsafeRunSync(),frozen.copy(status = AttemptStatus.Finished,result = Some(result)))
      val after = f.resume(start)
      assertEquals(after.revision,before.revision + 1)
      assertEquals(after.turn,2)
      assertEquals(after.latest.get.actions.map(_.runnerId).distinct.size,37)
      assertEquals(after.retries,before.retries)
      assert(stream.compile.drain.attempt.unsafeRunSync().isLeft)
      assertEquals(f.resume(start),after)
    }

  test("lost settlement acknowledgement reconciles once on a new transaction") {
    val t = Terminal()
    import t.*
    save(end.tick,release = false)
    val commit = f.db.transaction(c => FinishRaceMessage(session,current.revision,"first",frozen,result).plan(c))
    val lost = commit *> IO.raiseError[Unit](new java.sql.SQLException("commit reply lost"))
    val after = frozen.copy(status = AttemptStatus.Finished,result = Some(result))
    val reads = new java.util.concurrent.atomic.AtomicInteger()
    val writes = new java.util.concurrent.atomic.AtomicInteger()
    val busy = RuleViolation(ErrorCode.Busy,"Pool full.")
    val transient = IO.defer(if reads.getAndIncrement() == 0 then IO.raiseError(busy) else read)
    val delayed = IO.defer(if writes.getAndIncrement() == 0 then IO.raiseError(busy) else lost)
    RaceWriter.commit(delayed,transient,frozen,after).unsafeRunSync()
    assertEquals(reads.get(),2)
    assertEquals(writes.get(),2)
    assertEquals(f.resume(start).turn,2)
    assertEquals(read.unsafeRunSync(),after)
    assertEquals(intercept[RuleViolation](commit.unsafeRunSync()).code,ErrorCode.InvalidStage)
  }

  test("expired controller cannot renew, append, settle or release the next writer's lease") {
    val t = Terminal()
    import t.*
    save(end.tick - 1,release = false)
    val prior = read.unsafeRunSync()
    f.db.transaction { c =>
      for
        _ <- DatabaseFault.execute(c,s"UPDATE race_attempts SET held_until = 0 WHERE id = '${view.attemptId.value}'")
        stale <- RaceAttemptTable.checkpoint(c,prior,end.tick,trace,"first")
        second <- RaceAttemptTable.claim(c,start.careerId,view.attemptId,"second")
        late <- RaceAttemptTable.checkpoint(c,prior,end.tick,trace,"first")
        _ <- RaceAttemptTable.release(c,start.careerId,view.attemptId,"first")
        captured <- RaceAttemptTable.checkpoint(c,prior,end.tick,trace,"second")
      yield assert(!stale && second && !late && captured)
    }.unsafeRunSync()
    val late = f.db.transaction(c => FinishRaceMessage(session,current.revision,"first",frozen,result).plan(c))
    assertEquals(intercept[RuleViolation](late.unsafeRunSync()).code,ErrorCode.Conflict)
    assertEquals(read.unsafeRunSync(),frozen)
  }

  test("losing a live lease reports the original conflict and preserves the next writer") {
    val t = Terminal()
    import t.*
    val run = LiveRace(f.db,session,start.careerId,view.attemptId,view.pathVersion,false,5.millis)
      .run(Stream.never[IO]).evalTap { frame =>
        if frame.tick != 0 then IO.unit
        else f.db.transaction { c =>
          for
            _ <- DatabaseFault.execute(c,"UPDATE race_attempts SET held_until = 0")
            claimed <- RaceAttemptTable.claim(c,start.careerId,view.attemptId,"replacement")
          yield assert(claimed)
        }
      }.compile.drain.timeout(5.seconds)
    assertEquals(intercept[RuleViolation](run.unsafeRunSync()).code,ErrorCode.Conflict)
    assertEquals(read.unsafeRunSync(),original)
    assert(f.db.transaction(c => RaceAttemptTable.checkpoint(c,original,1,Vector.empty,"replacement")).unsafeRunSync())
  }

  test("failed release is observable and leaves the controller to expire") {
    val t = Terminal()
    import t.*
    val m = CheckpointMetrics()
    DatabaseFault.during(f.db,"race_attempts","UPDATE OF controller","OLD.controller IS NOT NULL AND NEW.controller IS NULL") {
      LiveRace(f.db,session,start.careerId,view.attemptId,view.pathVersion,false,metrics=m)
        .run(Stream.never[IO]).take(1).compile.drain.unsafeRunSync()
    }
    assertEquals(m.report("leaseReleaseFailures"),1L)
    assertEquals(m.report("live"),0L)
    f.db.transaction(c => DatabaseFault.execute(c,"UPDATE race_attempts SET held_until = 0")).unsafeRunSync()
    assert(stream.take(1).compile.lastOrError.unsafeRunSync().tick == 0)
  }

  test("a confirmed settlement does not open a cleanup transaction") {
    val t = Terminal()
    import t.*
    save(end.tick)
    val before = DatabaseFault.count(f.db)
    assert(stream.compile.onlyOrError.unsafeRunSync().finished)
    // Reserve, load engine, settle. The transaction that finishes the race also clears the lease.
    assertEquals(DatabaseFault.count(f.db) - before,3L)
    assertEquals(f.resume(start).turn,2)
  }
