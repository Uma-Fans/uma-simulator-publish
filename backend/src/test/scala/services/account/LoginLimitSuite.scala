package services.account

import cats.effect.{Deferred,IO,Ref}
import cats.effect.unsafe.implicits.global
import cats.effect.std.Semaphore
import cats.syntax.all.*
import scala.concurrent.duration.*
import services.account.utils.LoginLimit
import services.account.objects.apiTypes.SignInRequest
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

class LoginLimitSuite extends munit.FunSuite:
  private def request(name: String) = SignInRequest(name,"valid-test-secret",false)

  private def verify(gate: LoginLimit, source: String, q: SignInRequest)
      (lookup: SignInRequest => IO[IO[Unit]]): IO[Unit] =
    gate.signIn(source,q)(lookup)(IO.pure)

  private def refused[A](op: IO[A]): IO[Unit] = op.attempt.map {
    case Left(RuleViolation(ErrorCode.Busy,_)) => ()
    case other => fail("Expected a capacity refusal, got " + other)
  }

  test("only actual verifications consume quota, including failures, across fixed windows") {
    val clock = Ref.of[IO,Long](9L).unsafeRunSync()
    val gate = LoginLimit.create(250.millis,clock.get).unsafeRunSync()
    def login(ip: String, name: String) = verify(gate,ip,request(name))(_ => IO.pure(IO.unit))
    val work = for
      _ <- (0 until 64).toList.traverse_(n => login("one",s"player$n"))
      _ <- refused(login("one","another"))
      _ <- login("two","another")
      _ <- (1 to 7).toList.traverse_(_ => verify(gate,"two",request(" Another "))(_ => IO.pure(IO.raiseError[Unit](new Exception("wrong")))).attempt)
      _ <- refused(login("three","another"))
      _ <- clock.set(10) *> login("one","another")
    yield assertEquals(gate.metrics("loginQuotaRefused"),2L)
    work.unsafeRunSync()
  }

  test("cancelled waits, capacity and hash timeouts release slots and cost no attempt") {
    val gate = LoginLimit.create(150.millis,IO.pure(1)).unsafeRunSync()
    val run = for
      start <- List.fill(6)(Deferred[IO,Unit]).sequence
      done <- Deferred[IO,Unit]
      holders <- List(0,1).traverse(i =>
        verify(gate,"one",request(s"player$i"))(_ => IO.pure(start(i).complete(()).void *> done.get)).start)
      _ <- start.take(2).traverse_(_.get)
      waiting <- List(2,3,4,5).traverse(i =>
        verify(gate,"two",request("testing"))(_ => start(i).complete(()).as(IO.unit)).start)
      _ <- start.drop(2).traverse_(_.get)
      _ <- refused(verify(gate,"two",request("testing"))(_ => IO.raiseError(new AssertionError("should not perform lookup"))))
      _ <- waiting.traverse_(_.cancel)
      _ <- refused(verify(gate,"two",request("testing"))(_ => IO.pure(IO.unit)))
      _ <- done.complete(()) *> holders.traverse_(_.joinWithNever)
      _ <- verify(gate,"two",request("testing"))(_ => IO.pure(IO.unit)).replicateA_(8)
      _ <- refused(verify(gate,"two",request("testing"))(_ => IO.pure(IO.unit)))
    yield
      assertEquals(gate.metrics("loginCapacityRefused"),2L)
      assertEquals(gate.metrics("loginInFlight"),0L)
    run.timeout(4.seconds).unsafeRunSync()
  }

  test("the hash queue is FIFO, a cancelled waiter frees its place, and the timeout stops at acquisition") {
    val hashes = Semaphore[IO](2).unsafeRunSync()
    val gate = LoginLimit(hashes,2.seconds)
    def waitFor(n: Int): IO[Unit] = hashes.count.flatMap(count =>
      if count == -n.toLong then IO.unit else IO.cede *> waitFor(n))
    def run(i: Int)(body: IO[Unit]) = verify(gate,"peer",request(s"player$i"))(_ => IO.pure(body))
    val check = for
      log <- Ref.of[IO,Vector[Int]](Vector.empty)
      started <- List.fill(2)(Deferred[IO,Unit]).sequence
      hold <- List.fill(2)(Deferred[IO,Unit]).sequence
      workers <- List(0,1).traverse(i => run(i)(started(i).complete(()) *> hold(i).get).start)
      _ <- started.traverse_(_.get)
      queue <- List(2,3,4,5).traverse(i => run(i)(log.update(_ :+ i)).start.flatTap(_ => waitFor(i-1)))
      _ <- queue(1).cancel
      _ <- IO(assertEquals(gate.metrics("loginInFlight"),5L))
      _ <- hold.head.complete(()) *> workers.head.joinWithNever
      _ <- List(0,2,3).traverse_(i => queue(i).joinWithNever)
      _ <- hold.last.complete(()) *> workers.last.joinWithNever
      order <- log.get
      available <- hashes.available
      short <- LoginLimit.create(100.millis)
      _ <- verify(short,"peer",request("viewer"))(_ => IO.pure(IO.sleep(140.millis)))
    yield
      assertEquals(order,Vector(2,4,5))
      assertEquals(available,2L)
      assertEquals(gate.metrics("loginInFlight"),0L)
    check.timeout(5.seconds).unsafeRunSync()
  }

  test("global and peer limits renew only at the fixed minute boundary") {
    val clock = Ref.of[IO,Long](15L).unsafeRunSync()
    val gate = LoginLimit.create(clock = clock.get).unsafeRunSync()
    val run = (0 until 160).toList.traverse_ { i =>
      verify(gate,"source" + i % 3,request(s"user$i"))(_ => IO.pure(IO.unit))
    } *> refused(verify(gate,"free",request("free"))(_ => IO.pure(IO.unit)))
    (run *> clock.set(16L) *> run).unsafeRunSync()
    assertEquals(gate.metrics("loginQuotaRefused"),2L)
  }

  test("session issuance retains admission but releases the password worker") {
    val hashes = Semaphore[IO](2).unsafeRunSync()
    val gate = LoginLimit(hashes = hashes)
    val run = for
      writing <- List.fill(6)(Deferred[IO,Unit]).sequence
      release <- Deferred[IO,Unit]
      writers <- writing.zipWithIndex.traverse { (started,i) =>
        gate.signIn("peer",request(s"user$i"))(_ => IO.pure(IO.unit)) { _ =>
          started.complete(()) *> release.get
        }.start
      }
      _ <- writing.traverse_(_.get)
      free <- hashes.available
      _ <- IO(assertEquals(free,2L))
      _ <- IO(assertEquals(gate.metrics("loginInFlight"),6L))
      _ <- refused(verify(gate,"peer",request("extra"))(_ => IO.pure(IO.unit)))
      _ <- writers.head.cancel
      failure = new Exception("session write failed")
      result <- gate.signIn("peer",request("extra"))(_ => IO.pure(IO.unit))(
        _ => IO.raiseError[Unit](failure)).attempt
      _ <- IO(assertEquals(result,Left(failure)))
      _ <- release.complete(()) *> writers.tail.traverse_(_.joinWithNever)
    yield assertEquals(gate.metrics("loginInFlight"),0L)
    run.timeout(5.seconds).unsafeRunSync()
  }
