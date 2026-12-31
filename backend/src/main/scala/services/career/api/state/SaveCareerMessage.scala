package services.career.api.state

import cats.effect.IO
import java.sql.Connection
import services.career.objects.Career
import services.career.tables.CareerTable.CareerTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Commit the next revision of an authorized command inside its caller's transaction. */
final case class SaveCareerMessage(updated: Career) extends APIMessage[Career]:
  def plan(connection: Connection): IO[Career] =
    val next = updated.copy(revision = updated.revision + 1)
    CareerTable.saveIfCurrent(connection, next, updated.revision)
      .flatMap(ok => RuleViolation.check(ok, ErrorCode.StaleRevision, "Reload your career.")).as(next)
