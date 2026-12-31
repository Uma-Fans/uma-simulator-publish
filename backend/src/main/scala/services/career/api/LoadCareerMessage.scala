package services.career.api

import cats.effect.IO
import java.sql.Connection
import services.account.objects.UserId
import services.career.api.state.AccessCareerMessage
import services.career.objects.{CareerId,CareerStatus}
import services.career.objects.apiTypes.CareerSnapshot
import services.career.tables.RunnerTable.RunnerTable
import services.catalog.api.PinnedCatalogMessage
import services.skills.tables.SkillBookTable.SkillBookTable
import services.system.api.{APIMessage,RuleViolation}

/** Check the selected save even when the client skipped resume. Reuse the validated facts in this transaction. */
final case class LoadCareerMessage(owner: UserId, careerId: CareerId, revision: Option[Int] = None)
    extends APIMessage[CareerSnapshot]:
  def plan(connection: Connection): IO[CareerSnapshot] =
    for
      c <- AccessCareerMessage(owner,careerId,revision).plan(connection)
      data <- PinnedCatalogMessage(c.version,verifyStored = true).plan(connection)
      roster <- RunnerTable.all(connection,c.id)
      books <- SkillBookTable.all(connection,c.id).map(_.toMap)
      _ <- IO.raiseUnless(roster.size == data.schedules.size && roster.map(_.characterId).toSet == data.schedules.keySet &&
        roster.forall(r =>
        data.profiles.get(r.profileId).exists(_.characterId == r.characterId)) &&
        roster.map(_.runnerId).toSet == books.keySet && books.values.forall(b =>
          b.learned.forall(data.skills.contains) && b.hints.keys.forall(data.skills.contains)))(
        RuleViolation.incompatible("career participants and skill books"))
      trainee <- IO.fromOption(roster.find(_.runnerId == c.trainee))(RuleViolation.incompatible("the trainee"))
      expected = c.status match
        case CareerStatus.Ended | CareerStatus.Champion => Set.empty
        case CareerStatus.Exploring | CareerStatus.Training | CareerStatus.Racing | CareerStatus.AwaitingRetry =>
          books.keySet - c.trainee
      _ <- IO.raiseUnless(c.plans.size == expected.size && c.plans.map(_.runnerId).toSet == expected &&
        c.plans.forall(p => p.courseId.forall(data.courses.contains) &&
          p.activity.forall(kind => data.activities.exists(_.kind == kind))))(
        RuleViolation.incompatible("the saved NPC plans"))
      goal = data.schedules(trainee.characterId).goals.find(_.turn == c.turn)
    yield CareerSnapshot(c,data,roster,books,goal)
