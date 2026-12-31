package services.skills.api

import cats.effect.IO
import java.sql.Connection
import services.career.api.state.SaveCareerMessage
import services.career.api.LoadCareerMessage
import services.account.objects.UserId
import services.career.objects.CareerStatus
import services.career.tables.RunnerTable.RunnerTable
import services.skills.objects.apiTypes.*
import services.skills.tables.SkillBookTable.SkillBookTable
import services.skills.utils.Offers
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Buy for the owned trainee only. The router already checked the request receipt. */
final case class LearnSkillMessage(owner: UserId, request: LearnSkillRequest)
    extends APIMessage[LearnSkillResponse]:
  def plan(connection: Connection): IO[LearnSkillResponse] =
    for
      snapshot <- LoadCareerMessage(owner,request.careerId,Some(request.expectedRevision)).plan(connection)
      c = snapshot.career
      _ <- RuleViolation.check(c.status == CareerStatus.Exploring, ErrorCode.InvalidStage,
        "Finish the active session first.")
      data = snapshot.data
      runner = snapshot.roster.find(_.runnerId == c.trainee).get
      book = snapshot.books(c.trainee)
      offer <- RuleViolation.expect(Offers.list(data,runner.profileId,book)
        .find(s => s.skillId == request.skillId && !s.learned && !s.exclusive && s.cost > 0),
        ErrorCode.Unavailable, "This skill is already learned or unavailable.")
      _ <- RuleViolation.check(runner.points >= offer.cost, ErrorCode.InsufficientPoints, "Earn more skill points.")
      next <- SaveCareerMessage(c).plan(connection)
      remaining = runner.points - offer.cost
      _ <- RunnerTable.save(connection,c.id,runner.copy(points = remaining))
      _ <- SkillBookTable.save(connection,c.id,c.trainee,book.copy(learned = book.learned :+ offer.skillId))
    yield LearnSkillResponse(offer.skillId,offer.cost,remaining,next.revision)
