package services.account.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.*
import services.account.objects.apiTypes.SignInResponse
import services.account.tables.AccountTable.AccountTable
import services.account.tables.SessionTable.SessionTable
import services.account.utils.Credentials
import services.catalog.api.ReadCatalogMessage
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.{ErrorCode, Protocol}

/** The only constructor is account-internal. Never decode an Account from the wire. */
final case class SignInMessage private[account] (verified: Account, local: Boolean, register: Boolean)
    extends APIMessage[SignInResponse]:
  def plan(connection: Connection): IO[SignInResponse] =
    for
      _ <- IO.whenA(local || register) {
        AccountTable.insert(connection,verified).flatMap(created =>
          RuleViolation.check(created || local,ErrorCode.Conflict,"Account name is taken."))
      }
      locked <- AccountTable.lockCommands(connection,verified.id)
      current <- AccountTable.findByName(connection,verified.name)
      _ <- RuleViolation.check(locked && current.contains(verified),ErrorCode.Unauthorized,"Invalid account or password.")
      now <- IO.realTime.map(_.toMillis)
      token <- IO.blocking(Credentials.token())
      session = Session(verified.id,now + Protocol.MillisPerDay,SessionHandle(Credentials.hash(token)))
      _ <- SessionTable.issue(connection,session)
      catalog <- ReadCatalogMessage().plan(connection)
    yield SignInResponse(token,verified.name,session.expires,local,Protocol.Version,catalog.version,
      Protocol.utcDay(now),(Protocol.MillisPerDay - Math.floorMod(now,Protocol.MillisPerDay)).toInt)
