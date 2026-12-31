package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.career.api.state.SaveCareerMessage
import services.career.api.LoadCareerMessage
import services.career.api.turn.ResolveTurnMessage
import services.account.api.RequireSessionMessage
import services.account.objects.Session
import services.account.tables.AccountTable.AccountTable
import services.career.objects.*
import services.race.objects.*
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Internal settlement. The controller has already committed the entire terminal trace.
  * Lock the account before touching the attempt or any participant rows.
  */
final case class FinishRaceMessage(session: Session, revision: Int, controller: String,
    frozen: RaceAttempt, result: RaceResult) extends APIMessage[Career]:
  def plan(connection: Connection): IO[Career] =
    for
      locked <- AccountTable.lockCommands(connection,session.userId)
      _ <- RuleViolation.check(locked,ErrorCode.Unauthorized,"Sign in again to resume.")
      _ <- RequireSessionMessage(session,protectWrite = true).plan(connection)
      snapshot <- LoadCareerMessage(session.userId,frozen.careerId).plan(connection)
      c = snapshot.career
      _ <- RuleViolation.check(c.status == CareerStatus.Racing && c.attempt.contains(result.attemptId),
        ErrorCode.InvalidStage, "This race has already ended.")
      _ <- RuleViolation.check(c.revision == revision,ErrorCode.StaleRevision,"Reload the career before resuming.")
      found <- RaceAttemptTable.find(connection,c.id,result.attemptId)
      a <- RuleViolation.expect(found.filter(_.status == AttemptStatus.Pending),ErrorCode.Conflict,"Attempt ended.")
      ids = result.order.map(_.runnerId)
      _ <- RuleViolation.check(a == frozen && a.result.isEmpty && a.turn == c.turn && a.setup.version == c.version &&
        a.setup.controlled.contains(c.trainee) && ids.contains(c.trainee) && ids.size == ids.distinct.size &&
        ids.toSet == a.setup.entries.map(_.runnerId).toSet && result.courseId == a.setup.courseId &&
        result.ticks == a.tick && a.tick > 0,ErrorCode.Conflict,"Inconsistent race result.")
      place = ids.indexOf(c.trainee)
      _ <- RuleViolation.check(result.order.forall(f => Finish.crossed(f) || f.seconds == Finish.DidNotFinish),
        ErrorCode.Conflict,"Invalid crossing time.")
      saved <- RaceAttemptTable.finish(connection,a,result,controller)
      _ <- RuleViolation.check(saved,ErrorCode.Conflict,"Controller expired. Reload this race.")
      missed = a.goal.exists(g => place >= g.top || !Finish.crossed(result.order(place)))
      next <- if missed && c.retries > 0 then
        SaveCareerMessage(c.copy(status = CareerStatus.AwaitingRetry)).plan(connection)
      else ResolveTurnMessage(snapshot,a.otherEvents,race = Some(result)).plan(connection)
    yield next
