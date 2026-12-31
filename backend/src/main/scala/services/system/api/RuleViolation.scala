package services.system.api

import cats.effect.IO
import services.system.objects.ErrorCode

/** Only these client-safe errors cross the transport boundary. */
final case class RuleViolation(code: ErrorCode, detail: String)
    extends RuntimeException(detail) with scala.util.control.NoStackTrace

object RuleViolation:
  def incompatible(part: String): RuleViolation =
    RuleViolation(ErrorCode.Incompatible,
      s"Incompatible save. Check $part. Keep the original. Restore a known good backup to a separate location.")

  def check(ok: Boolean, code: ErrorCode, detail: => String): IO[Unit] =
    if ok then IO.unit else IO.raiseError(RuleViolation(code, detail))

  def expect[A](value: Option[A], code: ErrorCode, detail: => String): IO[A] =
    IO.fromOption(value)(RuleViolation(code, detail))
