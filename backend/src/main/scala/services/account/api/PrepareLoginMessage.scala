package services.account.api

import cats.effect.IO
import java.sql.Connection
import java.util.UUID
import services.account.objects.{Account,UserId}
import services.account.objects.apiTypes.SignInRequest
import services.account.tables.AccountTable.AccountTable
import services.account.utils.Credentials
import services.system.api.{APIMessage,RuleViolation}
import services.system.objects.ErrorCode

/** Freeze one record in a short snapshot. Only the deferred step performs password work. */
private[account] final case class PrepareLoginMessage(request: SignInRequest, launchSecret: Option[String])
    extends APIMessage[IO[SignInMessage]]:
  def plan(connection: Connection): IO[IO[SignInMessage]] =
    launchSecret match
      case Some(key) =>
        RuleViolation.check(Credentials.equal(request.secret,key),ErrorCode.Unauthorized,"Invalid launch key.")
          .as(IO.pure(SignInMessage(Account(UserId("local"),"local","",""),local = true,register = false)))
      case None =>
        // Hosted requests have already passed LoginLimit before borrowing this snapshot.
        for
          found <- AccountTable.findByName(connection,request.name)
          _ <- RuleViolation.check(!request.register || found.isEmpty,ErrorCode.Conflict,"Account name is taken.")
        yield verify(request.name,found)

  private def verify(name: String, found: Option[Account]): IO[SignInMessage] =
    IO.blocking {
      val salt = found.fold(Credentials.token())(_.salt)
      val digest = Credentials.derive(request.secret,salt)
      val account = if request.register then Account(UserId(UUID.randomUUID().toString),name,salt,digest)
        else found.filter(a => Credentials.equal(a.digest,digest)).getOrElse(
          throw RuleViolation(ErrorCode.Unauthorized,"Invalid account or password."))
      SignInMessage(account,local = false,register = request.register)
    }
