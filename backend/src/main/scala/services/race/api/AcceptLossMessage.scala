package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.career.api.LoadCareerMessage
import services.career.api.turn.ResolveTurnMessage
import services.account.objects.UserId
import services.career.objects.TurnResult
import services.race.objects.apiTypes.AcceptLossRequest
import services.system.api.APIMessage

final case class AcceptLossMessage(owner: UserId, request: AcceptLossRequest) extends APIMessage[TurnResult]:
  def plan(connection: Connection): IO[TurnResult] =
    for
      snapshot <- LoadCareerMessage(owner,request.careerId,Some(request.expectedRevision)).plan(connection)
      c = snapshot.career
      failed <- MissedGoalMessage(c,request.attemptId).plan(connection)
      next <- ResolveTurnMessage(snapshot,failed.otherEvents,race = failed.result).plan(connection)
    yield next.latest.get
