package services.race.api

import cats.effect.IO
import cats.syntax.all.*
import java.sql.Connection
import services.career.api.LoadCareerMessage
import services.account.objects.UserId
import services.career.objects.apiTypes.CareerRequest
import services.race.objects.apiTypes.{RaceReview, ReviewList}
import services.race.tables.RaceAttemptTable.RaceAttemptTable
import services.system.api.{APIMessage, RuleViolation}

/** Includes discarded attempts for review. Never publish seeds or credentials. */
final case class RaceHistoryMessage(owner: UserId, request: CareerRequest) extends APIMessage[ReviewList]:
  def plan(connection: Connection): IO[ReviewList] =
    for
      snapshot <- LoadCareerMessage(owner,request.careerId).plan(connection)
      c = snapshot.career
      history <- RaceAttemptTable.history(connection,c.id)
      reviews <- history.traverse { a =>
        IO.fromOption(a.result)(RuleViolation.incompatible("a recorded result")).map(result =>
          RaceReview(a.turn,a.status,result,a.setup.pathVersion))
      }
    yield ReviewList(reviews)
