package services.training.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.api.ReadVenuesMessage
import services.career.api.state.SaveCareerMessage
import services.career.api.LoadCareerMessage
import services.account.objects.UserId
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode
import services.training.objects.apiTypes.*
import services.training.tables.TrainingSessionTable.TrainingSessionTable
import services.training.utils.Drills

final case class CheckpointTrainingMessage(owner: UserId, request: CheckpointRequest)
    extends APIMessage[TrainingSessionView]:
  def plan(connection: Connection): IO[TrainingSessionView] =
    val q = request
    for
      snapshot <- LoadCareerMessage(owner,q.careerId,Some(q.expectedRevision)).plan(connection)
      c = snapshot.career
      venues <- ReadVenuesMessage().plan(connection)
      s <- ActiveSessionMessage(c,q.sessionId,venues).plan(connection)
      now <- IO.realTime.map(_.toMillis)
      _ <- RuleViolation.check(q.index == Drills.progress(s) && Drills(venues.layouts(s.layoutVersion)).valid(s,Vector(q.sample),now),
        ErrorCode.InvalidEvidence,"The recorded movement did not match this section. Reload to retry it.")
      updated = s.copy(samples = s.samples :+ q.sample)
      _ <- TrainingSessionTable.progress(connection,c.id,updated)
      next <- SaveCareerMessage(c).plan(connection)
      view <- ViewSessionMessage(next,Some(updated)).plan(connection)
    yield view
