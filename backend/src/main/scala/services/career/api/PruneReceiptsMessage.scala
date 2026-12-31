package services.career.api

import cats.effect.IO
import java.sql.Connection
import services.career.tables.CommandReceiptTable.CommandReceiptTable
import services.career.tables.ReceiptCutoffTable.ReceiptCutoffTable
import services.system.api.APIMessage

/** Use only a committed boundary. A slow batch never holds the admission row exclusively. */
final case class PruneReceiptsMessage(limit: Int) extends APIMessage[Int]:
  def plan(connection: Connection): IO[Int] =
    for
      first <- ReceiptCutoffTable.current(connection)
      removed <- CommandReceiptTable.pruneBefore(connection,first,limit)
    yield removed
