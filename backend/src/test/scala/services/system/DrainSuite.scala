package services.system

import cats.effect.{Deferred,IO}
import cats.effect.unsafe.implicits.global
import fs2.Stream
import scala.concurrent.duration.*
import services.system.api.RuleViolation
import services.system.objects.ErrorCode
import services.system.utils.Drain

class DrainSuite extends munit.FunSuite:
  test("stop accepting, interrupt streams, wait for cleanup and permit outstanding requests to commit") {
    val gate = Drain.create.unsafeRunSync()
    val flow = for
      start <- Deferred[IO,Unit]
      ticket <- Deferred[IO,Unit]
      commit <- Deferred[IO,Unit]
      cleanup <- Deferred[IO,Unit]
      blocked <- gate.request(ticket.complete(()) *> commit.get).start
      worker <- gate.connection(gate.interruptOnStop((Stream.eval(start.complete(())) ++ Stream.never[IO])
        .onFinalize(cleanup.complete(()).void))).compile.drain.start
      _ <- start.get *> ticket.get
      result <- gate.shutdown(2.seconds).start
      _ <- cleanup.get
      _ <- worker.joinWithNever
      _ <- IO(assert(!gate.accepting))
      refused <- gate.request(IO.unit).attempt
      _ <- IO(assert(refused.left.exists { case RuleViolation(ErrorCode.Unavailable,_) => true; case _ => false }))
      _ <- commit.complete(()) *> blocked.joinWithNever
      ok <- result.joinWithNever
    yield assert(ok)
    flow.timeout(4.seconds).unsafeRunSync()
  }

  test("a drain deadline cannot silently report success") {
    val gate = Drain.create.unsafeRunSync()
    val ready = Deferred[IO,Unit].unsafeRunSync()
    gate.request(ready.complete(()) *> IO.never[Unit]).background.use { _ =>
      ready.get *> gate.shutdown(30.millis).map(ok => assert(!ok))
    }.timeout(2.seconds).unsafeRunSync()
  }

  test("a stopped upgrade cannot subscribe, run SQL or start maintenance") {
    val gate = Drain.create.unsafeRunSync()
    val forbidden = IO.raiseError[Boolean](new AssertionError("late work"))
    val upgrade = gate.connection(Stream.eval(forbidden))
    val work = for
      empty <- gate.shutdown(1.second)
      frames <- upgrade.compile.toList
      ready <- gate.readiness(forbidden)
      batch <- gate.maintenance(forbidden)
    yield assert(empty && frames.isEmpty && !ready && batch.isEmpty && gate.metrics("inFlight") == 0)
    work.unsafeRunSync()
  }

  test("drain holds the socket through its final frame and waits for admitted probes and batches") {
    val gate = Drain.create.unsafeRunSync()
    val work = for
      started <- Deferred[IO,Unit]
      reading <- Deferred[IO,Unit]
      running <- Deferred[IO,Unit]
      sent <- Deferred[IO,Unit]
      closed <- Deferred[IO,Unit]
      release <- Deferred[IO,Unit]
      frames = gate.interruptOnStop(Stream.exec(started.complete(()).void) ++ Stream.never[IO])
      connection <- gate.connection(frames ++ Stream.emit(1)).evalMap(_ =>
        sent.complete(()) *> closed.get).compile.drain.start
      probe <- gate.readiness(reading.complete(()) *> release.get.as(true)).start
      batch <- gate.maintenance(running.complete(()) *> release.get.as(3)).start
      _ <- started.get *> reading.get *> running.get
      result <- gate.shutdown(2.seconds).start
      _ <- sent.get
      _ <- IO(assertEquals(gate.metrics("inFlight"),3L))
      _ <- release.complete(())
      ok <- probe.joinWithNever
      count <- batch.joinWithNever
      _ <- IO(assert(!ok && count.contains(3) && gate.metrics("inFlight") == 1))
      _ <- closed.complete(()) *> connection.joinWithNever
      completed <- result.joinWithNever
    yield assert(completed && gate.metrics("inFlight") == 0)
    work.timeout(4.seconds).unsafeRunSync()
  }
