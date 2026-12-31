package services.account.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.{Session,UserId}
import services.account.objects.apiTypes.SignOutResponse
import services.account.tables.AccountTable.AccountTable
import services.account.tables.SessionTable.SessionTable
import services.system.api.{NoRequestMessage,RuleViolation}
import services.system.objects.ErrorCode

/** The router supplies the verified login. The caller cannot choose a session or an account. */
final case class SignOutMessage(session: Session) extends NoRequestMessage[SignOutResponse]:
  def plan(connection: Connection): IO[SignOutResponse] =
    for
      _ <- RuleViolation.check(session.userId != UserId("local"),ErrorCode.Forbidden,
        "Local careers close with the local game.")
      locked <- AccountTable.lockCommands(connection,session.userId)
      _ <- RuleViolation.check(locked,ErrorCode.Unauthorized,"Sign in again.")
      removed <- SessionTable.revoke(connection,session)
      _ <- RuleViolation.check(removed,ErrorCode.Unauthorized,"Session already ended.")
    yield SignOutResponse(true)
