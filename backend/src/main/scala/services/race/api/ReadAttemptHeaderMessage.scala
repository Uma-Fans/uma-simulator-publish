package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.career.api.LoadCareerMessage
import services.account.objects.UserId
import services.career.objects.*
import services.race.objects.*
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** The stream is authorized for one exact career, attempt and use (control or read-only replay). */
final case class ReadAttemptHeaderMessage(owner: UserId, careerId: CareerId, id: AttemptId, replay: Boolean)
    extends APIMessage[RaceAttemptHeader]:
  def plan(connection: Connection): IO[RaceAttemptHeader] =
    for
      snapshot <- LoadCareerMessage(owner,careerId).plan(connection)
      c = snapshot.career
      found <- RaceAttemptTable.header(connection,c.id,id)
      a <- IO.fromOption(found)(if c.attempt.contains(id) then RuleViolation.incompatible("the active race")
        else RuleViolation(ErrorCode.NotFound,"Unknown attempt."))
      _ <- IO.raiseUnless(a.setup.version == c.version && a.setup.controlled.contains(c.trainee) &&
        (!c.attempt.contains(id) || a.turn == c.turn))(RuleViolation.incompatible("the race participants or turn"))
      allowed = if replay then a.status != AttemptStatus.Pending && a.result.isDefined
        else a.status == AttemptStatus.Pending && c.status == CareerStatus.Racing && c.attempt.contains(id)
      _ <- RuleViolation.check(allowed,ErrorCode.InvalidStage,
        "The selected attempt is no longer available in this mode.")
    yield a
