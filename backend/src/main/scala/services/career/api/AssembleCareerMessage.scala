package services.career.api

import cats.effect.IO
import java.sql.Connection
import services.career.objects.*
import services.career.objects.apiTypes.*
import services.skills.api.SkillOffersMessage
import services.training.api.{TrainingOptionsMessage, ViewSessionMessage}
import services.race.api.ViewAttemptMessage
import services.catalog.objects.Catalog
import services.skills.objects.SkillBook
import services.training.objects.Friendship
import services.system.api.APIMessage

/** Project the same preloaded, version-pinned facts for creation and resume. */
final case class AssembleCareerMessage(career: Career, data: Catalog, runners: Vector[RunnerRecord],
    books: Map[RunnerId,SkillBook], bonds: Vector[Friendship]) extends APIMessage[CareerView]:
  def plan(connection: Connection): IO[CareerView] =
    val roster = runners.map { runner =>
      val goal = data.schedules(runner.characterId).goals.find(_.turn >= career.turn)
      val friendship = bonds.find(b => Set(b.lower,b.higher) == Set(career.trainee,runner.runnerId))
      RunnerState(runner,books(runner.runnerId),goal,friendship.fold(0)(_.level),
        career.plans.find(_.runnerId == runner.runnerId))
    }
    val trainee = roster.find(_.record.runnerId == career.trainee).get
    for
      offers <- SkillOffersMessage(data,trainee.record.profileId,trainee.skills).plan(connection)
      training <- TrainingOptionsMessage(data,trainee.record).plan(connection)
      session <- (if career.session.isDefined then ViewSessionMessage(career).plan(connection).map(Some(_)) else IO.pure(None))
      attempt <- if career.attempt.isDefined then ViewAttemptMessage(career).plan(connection).map(Some(_)) else IO.pure(None)
    yield CareerView(career.id,career.trainee,career.turn,career.status,career.revision,career.retries,roster,
      offers,training,data.schedules(trainee.record.characterId).goals,session,attempt,career.latest,career.version,career.rules)
