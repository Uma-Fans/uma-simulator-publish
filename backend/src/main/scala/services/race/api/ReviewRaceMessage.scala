package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.UserId
import services.race.objects.apiTypes.*
import services.system.api.{APIMessage, RuleViolation}

/** Read-only starting grid and visual parameters. A replay cannot acquire control. */
final case class ReviewRaceMessage(owner: UserId, request: RaceHistoryRequest) extends APIMessage[RaceAttemptView]:
  def plan(connection: Connection): IO[RaceAttemptView] =
    for
      a <- ReadAttemptHeaderMessage(owner,request.careerId,request.attemptId,true).plan(connection)
      s = a.setup
      player <- IO.fromOption(s.controlled)(RuleViolation.incompatible("the controlled runner"))
      env <- IO.fromEither(s.environment.left.map(_ => RuleViolation.incompatible("the race environment")))
    yield RaceAttemptView(s.attemptId,s.courseId,env.pathVersion.value,s.entries,player,a.goal,a.result,
      0,0,s.condition,env.season,env.weather)
