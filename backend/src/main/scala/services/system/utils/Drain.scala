package services.system.utils

import cats.effect.{Deferred,IO,Resource}
import fs2.Stream
import scala.concurrent.duration.*
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

/** Stop admission before interrupting streams. Keep transport and pool alive while finalizers run. */
private[system] final class Drain private (stopping: Deferred[IO,Unit], idle: Deferred[IO,Unit]):
  private var started = 0L
  private var active = 0
  private[system] def accepting: Boolean = synchronized(started == 0L)
  private[system] def metrics: Map[String,Long] = synchronized {
    Map("drainMs" -> (if accepting then 0L else (System.nanoTime() - started) / 1000000L),
      "inFlight" -> active.toLong)
  }
  private val ticket = Resource.make(IO(synchronized {
    val allowed = started == 0L
    if allowed then active += 1
    allowed
  }))(allowed => IO.whenA(allowed)(IO(synchronized {
    active -= 1
    !accepting && active == 0
  }).ifM(idle.complete(()).void,IO.unit)))

  private[system] def request[A](run: IO[A]): IO[A] = ticket.use { allowed =>
    if allowed then run else IO.raiseError(RuleViolation(ErrorCode.Unavailable,"Server shutting down. Reconnect to resume."))
  }

  private[system] def readiness(check: IO[Boolean]): IO[Boolean] =
    ticket.use(allowed => if allowed then check.timeout(2500.millis) else IO.pure(false))
      .handleError(_ => false).map(ok => ok && accepting)

  private[system] def maintenance[A](batch: IO[A]): IO[Option[A]] =
    ticket.use(allowed => if allowed then batch.map(Some(_)) else IO.pure(None))

  // The HTTP upgrade may never be subscribed. Only an admitted subscription can start a controller.
  private[system] def connection[A](outgoing: Stream[IO,A]): Stream[IO,A] =
    Stream.resource(ticket).flatMap(allowed => if allowed then outgoing else Stream.empty)

  private[system] def interruptOnStop[A](work: Stream[IO,A]): Stream[IO,A] =
    work.interruptWhen(stopping.get.attempt)

  private[system] def shutdown(budget: FiniteDuration): IO[Boolean] =
    IO(synchronized {
      started = System.nanoTime()
      active == 0
    }).flatMap(empty => stopping.complete(()) *>
      (if empty then IO.pure(true) else idle.get.as(true).timeoutTo(budget,IO.pure(false))))

private[system] object Drain:
  private[system] def create: IO[Drain] =
    for
      stopping <- Deferred[IO,Unit]
      idle <- Deferred[IO,Unit]
    yield new Drain(stopping,idle)
