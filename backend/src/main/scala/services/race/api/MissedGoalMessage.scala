package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.career.objects.{Career, CareerStatus}
import services.race.objects.*
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Only the last missed mandatory goal may be retried or conceded. */
final case class MissedGoalMessage(career: Career, id: AttemptId) extends APIMessage[RaceAttempt]:
  def plan(connection: Connection): IO[RaceAttempt] =
    for
      _ <- RuleViolation.check(career.status == CareerStatus.AwaitingRetry && career.attempt.contains(id),
        ErrorCode.InvalidStage, "No pending decision for this attempt.")
      found <- RaceAttemptTable.find(connection,career.id,id)
      failed <- IO.fromOption(found.filter(a => a.turn == career.turn && a.status == AttemptStatus.Finished &&
        a.setup.version == career.version && a.setup.controlled.contains(career.trainee) &&
        a.goal.exists(g => a.result.exists(_.order.zipWithIndex.exists { (finish,index) =>
          finish.runnerId == career.trainee && (!Finish.crossed(finish) || index >= g.top)
        }))))(
        RuleViolation.incompatible("the failed race and required goal"))
    yield failed
