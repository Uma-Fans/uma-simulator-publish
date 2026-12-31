package services.career.api.state

import cats.effect.IO
import java.sql.Connection
import services.account.objects.UserId
import services.career.objects.*
import services.career.tables.CareerTable.CareerTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Authorize the career header, including revision, trainee identity and stage links. */
final case class AccessCareerMessage(owner: UserId, careerId: CareerId, revision: Option[Int] = None)
    extends APIMessage[Career]:
  def plan(connection: Connection): IO[Career] =
    for
      record <- CareerTable.findOwned(connection,owner,careerId)
      c <- RuleViolation.expect(record,ErrorCode.NotFound,"Career unavailable.")
      _ <- RuleViolation.check(revision.forall(_ == c.revision),ErrorCode.StaleRevision,
        "This career changed. Reload its latest turn.")
      racing = c.status == CareerStatus.Racing || c.status == CareerStatus.AwaitingRetry
      _ <- IO.raiseUnless(c.rules == 1 && racing == c.attempt.isDefined &&
        (c.status == CareerStatus.Training) == c.session.isDefined)(RuleViolation.incompatible("the active career stage"))
    yield c
