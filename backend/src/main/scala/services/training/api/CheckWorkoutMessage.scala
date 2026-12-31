package services.training.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.api.ReadVenuesMessage
import services.career.objects.Career
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode
import services.training.objects.{TrainingMode, WorkoutResult}
import services.training.objects.apiTypes.*
import services.training.utils.Drills

final case class CheckWorkoutMessage(c: Career, q: CompleteTrainingRequest) extends APIMessage[WorkoutResult]:
  def plan(connection: Connection): IO[WorkoutResult] =
    for
      venues <- ReadVenuesMessage().plan(connection)
      s <- ActiveSessionMessage(c,q.sessionId,venues).plan(connection)
      now <- IO.realTime.map(_.toMillis)
      complete = s.copy(samples = s.samples ++ q.samples)
      valid = s.mode match
        case TrainingMode.Automatic => q.samples.isEmpty
        case TrainingMode.Manual => Drills(venues.layouts(s.layoutVersion)).valid(s,q.samples,now) && Drills.progress(complete) == s.targets.size
      _ <- RuleViolation.check(valid,ErrorCode.InvalidEvidence,"Incomplete or invalid workout inputs.")
      report = Drills(venues.layouts(s.layoutVersion)).report(complete)
    yield WorkoutResult(complete,report)
