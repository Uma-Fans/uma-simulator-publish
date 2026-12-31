package services.account

import cats.effect.IO
import java.sql.Connection
import services.account.objects.{Session,SessionHandle,UserId}
import services.account.tables.SessionTable.SessionTable
import services.account.utils.Credentials

/** Authenticate the original local owner even when its fixture has been restored to PostgreSQL. */
object SessionFixture:
  def issue(c: Connection, user: UserId): IO[Session] =
    for
      handle <- IO.blocking(SessionHandle(Credentials.hash(Credentials.token())))
      login = Session(user,Long.MaxValue,handle)
      _ <- SessionTable.issue(c,login)
    yield login
