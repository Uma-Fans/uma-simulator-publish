package services.training.api

import cats.effect.IO
import java.sql.Connection
import services.career.api.LoadCareerMessage
import services.career.api.turn.ResolveTurnMessage
import services.account.objects.UserId
import services.race.objects.RaceResult
import services.system.api.APIMessage
import services.training.objects.apiTypes.*
import services.training.tables.TrainingSessionTable.TrainingSessionTable

/** Accept only unrecorded inputs. Resolve stamina checks, bonds and all participants on one revision. */
final case class CompleteTrainingMessage(owner: UserId, request: CompleteTrainingRequest,
    events: Vector[RaceResult]) extends APIMessage[CompleteTrainingResponse]:
  def plan(connection: Connection): IO[CompleteTrainingResponse] =
    val q = request
    for
      snapshot <- LoadCareerMessage(owner,q.careerId,Some(q.expectedRevision)).plan(connection)
      c = snapshot.career
      workout <- CheckWorkoutMessage(c,q).plan(connection)
      _ <- TrainingSessionTable.progress(connection,c.id,workout.session)
      next <- ResolveTurnMessage(snapshot,events,workout = Some(workout)).plan(connection)
    yield CompleteTrainingResponse(next.latest.get,next.revision,workout.report.score)
