package services.account.utils

import cats.effect.{IO, Resource}
import cats.effect.std.Semaphore
import java.util.Locale
import java.util.concurrent.atomic.LongAdder
import scala.collection.mutable
import scala.concurrent.duration.*
import services.account.objects.apiTypes.SignInRequest
import services.system.api.RuleViolation
import services.system.objects.ErrorCode

private[account] object LoginLimit:
  private[account] def create(waitFor: FiniteDuration = 1.second,
      clock: IO[Long] = IO.monotonic.map(_.toMinutes)): IO[LoginLimit] =
    Semaphore[IO](2).map(hashes => new LoginLimit(hashes,waitFor,clock))

/** Bounded even before the account lookup. A capacity refusal never consumes a password attempt. */
private[account] final class LoginLimit(hashes: Semaphore[IO], waitFor: FiniteDuration = 1.second,
    clock: IO[Long] = IO.monotonic.map(_.toMinutes)):
  private val arrivals = new java.util.concurrent.Semaphore(6)
  private val admission = Resource.make(IO(arrivals.tryAcquire()))(ok => IO.whenA(ok)(IO(arrivals.release())))
  private val capacity = new LongAdder()
  private val quota = new LongAdder()
  private val attempts = mutable.Map.empty[String,Int]
  private var minute = Long.MinValue

  private[account] def metrics: Map[String,Long] = Map("loginCapacityRefused" -> capacity.sum(),
    "loginQuotaRefused" -> quota.sum(),"loginInFlight" -> (6L - arrivals.availablePermits()))

  private def check(source: String, name: Option[String], charge: Boolean): IO[Unit] =
    clock.flatMap(now => IO(synchronized {
      if minute < now then
        minute = now
        attempts.clear()
      val limits = List("all" -> 160, ("peer:" + source) -> 64) ++ name.map(n => ("name:" + n) -> 8)
      if limits.exists((k,n) => attempts.getOrElse(k,0) >= n) then
        quota.increment()
        throw RuleViolation(ErrorCode.Busy,"Too many sign-in attempts. Try again later.")
      if charge then limits.foreach((k,_) => attempts.update(k,attempts.getOrElse(k,0) + 1))
    }))

  private[account] def busy[A]: IO[A] = IO(capacity.increment()) *>
    IO.raiseError(RuleViolation(ErrorCode.Busy,"Sign-in busy. Retry shortly."))

  private[account] def signIn[A,B](source: String, request: SignInRequest)
      (lookup: SignInRequest => IO[IO[A]])(issue: A => IO[B]): IO[B] =
    admission.use { admitted =>
      if !admitted then busy
      else
        val name = request.name.trim.toLowerCase(Locale.ROOT)
        if !name.matches("[a-z0-9_.-]{3,32}") || request.secret.length < 12 || request.secret.length > 128 then
          check(source,None,true) *> IO.raiseError(RuleViolation(ErrorCode.BadRequest,
            "Use 3–32 account characters and a 12–128 character password."))
        else
          val charge = check(source,Some(name),true)
          check(source,Some(name),false) *> IO.defer(lookup(request.copy(name = name))).handleErrorWith {
            case e @ RuleViolation(ErrorCode.Conflict,_) => charge *> IO.raiseError(e)
            case other => IO.raiseError(other)
          }.flatMap { calculate =>
            // Race the resource acquisitions only. Cancellation releases even a late permit.
            hashes.permit.race(Resource.sleep[IO](waitFor)).use {
              case Left(_) => charge *> calculate
              case Right(_) => busy
            }
          }.flatMap(issue)
    }
