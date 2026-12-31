package services.account.api

import cats.effect.IO
import java.sql.Connection
import services.account.tables.SessionTable.SessionTable
import services.system.api.APIMessage

/** Housekeeping only. Session resolution always checks the expiry independently. */
final case class ExpireSessionsMessage(limit: Int) extends APIMessage[Int]:
  def plan(connection: Connection): IO[Int] =
    IO.realTime.flatMap(now => SessionTable.expireBatch(connection,now.toMillis,limit))
