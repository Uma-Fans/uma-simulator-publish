package services.career.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.UserId
import services.career.objects.*
import services.career.objects.apiTypes.{CareerCommand,CareerSnapshot}
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

final case class CheckRestMessage(owner: UserId, request: CareerCommand) extends APIMessage[CareerSnapshot]:
  def plan(connection: Connection): IO[CareerSnapshot] =
    for
      snapshot <- LoadCareerMessage(owner,request.careerId,Some(request.expectedRevision)).plan(connection)
      c = snapshot.career
      goal = snapshot.goal
      _ <- RuleViolation.check(c.status == CareerStatus.Exploring && goal.isEmpty,
        ErrorCode.InvalidStage,"Finish your current activity or required race first.")
    yield snapshot
