package services.account.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.{Session,SessionHandle}
import services.account.tables.SessionTable.SessionTable
import services.account.utils.Credentials
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Resolve an opaque token before constructing any player action. Internal only. */
final case class ResolveSessionMessage(token: String) extends APIMessage[Session]:
  def plan(connection: Connection): IO[Session] =
    for
      _ <- RuleViolation.check(token.matches("[0-9a-f]{64}"), ErrorCode.Unauthorized, "Sign in to continue.")
      found <- SessionTable.lookup(connection,SessionHandle(Credentials.hash(token)))
      now <- IO.realTime.map(_.toMillis)
      session <- RuleViolation.expect(found.filter(_.expires > now), ErrorCode.Unauthorized, "Session expired.")
    yield session
