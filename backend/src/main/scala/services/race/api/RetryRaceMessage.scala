package services.race.api

import cats.effect.IO
import java.sql.Connection
import java.util.UUID
import services.career.api.state.SaveCareerMessage
import services.career.api.LoadCareerMessage
import services.account.objects.UserId
import services.career.objects.CareerStatus
import services.career.objects.apiTypes.RetryRequest
import services.race.objects.*
import services.race.objects.apiTypes.RaceAttemptView
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Keep the original physics, field and gate draw. Every retry accepts manual movement, including retries of old saves. */
final case class RetryRaceMessage(owner: UserId, request: RetryRequest) extends APIMessage[RaceAttemptView]:
  def plan(connection: Connection): IO[RaceAttemptView] =
    val q = request
    for
      snapshot <- LoadCareerMessage(owner,q.careerId,Some(q.expectedRevision)).plan(connection)
      c = snapshot.career
      prior <- MissedGoalMessage(c,q.attemptId).plan(connection)
      _ <- RuleViolation.check(c.retries > 0,ErrorCode.Unavailable,"No retries left.")
      id <- IO.blocking(AttemptId(UUID.randomUUID().toString))
      seed <- IO.blocking(UUID.randomUUID().getLeastSignificantBits)
      field = prior.setup.entries.map(e => if e.runnerId == c.trainee then e.copy(style = q.style) else e)
      setup = prior.setup.copy(attemptId = id, entries = field, seed = seed, directControl = None,
        manualMovement = Some(true))
      saved <- RaceAttemptTable.supersede(connection,prior)
      _ <- RuleViolation.check(saved,ErrorCode.Conflict,"Already retried.")
      _ <- RaceAttemptTable.insert(connection,prior.copy(setup = setup,tick = 0,inputs = Vector.empty,
        result = None,status = AttemptStatus.Pending))
      next <- SaveCareerMessage(c.copy(retries = c.retries - 1,status = CareerStatus.Racing,
        attempt = Some(id))).plan(connection)
      view <- ViewAttemptMessage(next).plan(connection)
    yield view
