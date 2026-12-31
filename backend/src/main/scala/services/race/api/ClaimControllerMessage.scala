package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.career.objects.CareerId
import services.race.objects.AttemptId
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** The short lease is renewed by the checkpoint writer. A crash leaves it recoverable. */
final case class ClaimControllerMessage(career: CareerId, attempt: AttemptId, controller: String)
    extends APIMessage[Unit]:
  def plan(connection: Connection): IO[Unit] =
    for
      ok <- RaceAttemptTable.claim(connection,career,attempt,controller)
      _ <- RuleViolation.check(ok, ErrorCode.Busy, "Another controller is active. Reconnect in five seconds.")
    yield ()
