package services.account.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.Session
import services.account.tables.SessionTable.SessionTable
import services.system.api.{APIMessage,RuleViolation}
import services.system.objects.ErrorCode

/** Recheck an already resolved login. A protected write holds the session until commit
  * so a concurrent revocation cannot race a checkpoint or settlement.
  */
final case class RequireSessionMessage(session: Session, protectWrite: Boolean) extends APIMessage[Unit]:
  def plan(connection: Connection): IO[Unit] =
    for
      found <- SessionTable.lookup(connection,session.handle,protectWrite)
      now <- IO.realTime.map(_.toMillis)
      _ <- RuleViolation.check(found.contains(session) && session.expires > now,ErrorCode.Unauthorized,
        "Session ended. Sign in again to resume.")
    yield ()
