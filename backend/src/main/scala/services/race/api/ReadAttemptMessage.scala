package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.UserId
import services.career.objects.CareerId
import services.race.objects.{AttemptId, RaceAttempt}
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.APIMessage

/** Authorize the header before reconstructing the trace in the same transaction. */
final case class ReadAttemptMessage(owner: UserId, careerId: CareerId, id: AttemptId, replay: Boolean)
    extends APIMessage[RaceAttempt]:
  def plan(connection: Connection): IO[RaceAttempt] =
    for
      header <- ReadAttemptHeaderMessage(owner,careerId,id,replay).plan(connection)
      attempt <- RaceAttemptTable.withInputs(connection,header)
    yield attempt
