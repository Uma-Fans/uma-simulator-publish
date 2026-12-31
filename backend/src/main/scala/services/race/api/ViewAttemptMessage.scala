package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.career.objects.{Career,CareerStatus}
import services.race.objects.AttemptStatus
import services.race.objects.apiTypes.RaceAttemptView
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Never send the attempt seed or NPC-only results to an active controller. */
final case class ViewAttemptMessage(career: Career) extends APIMessage[RaceAttemptView]:
  def plan(connection: Connection): IO[RaceAttemptView] =
    for
      id <- RuleViolation.expect(career.attempt, ErrorCode.InvalidStage, "No active race.")
      found <- RaceAttemptTable.header(connection,career.id,id)
      a <- IO.fromOption(found)(RuleViolation.incompatible("the active race"))
      s = a.setup
      env <- IO.fromEither(s.environment.left.map(_ => RuleViolation.incompatible("the race environment")))
      _ <- IO.raiseUnless(a.turn == career.turn && env.version.value == career.version && s.controlled.contains(career.trainee) &&
        ((career.status == CareerStatus.Racing && a.status == AttemptStatus.Pending) ||
         (career.status == CareerStatus.AwaitingRetry && a.status == AttemptStatus.Finished)))(
        RuleViolation.incompatible("the active race and career stage"))
    yield RaceAttemptView(id,s.courseId,env.pathVersion.value,s.entries,career.trainee,a.goal,a.result,career.revision,
      a.tick.value,s.condition,env.season,env.weather)
