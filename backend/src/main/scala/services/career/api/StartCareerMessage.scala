package services.career.api

import cats.effect.IO
import java.sql.Connection
import java.util.UUID
import services.account.objects.UserId
import services.catalog.api.ReadCatalogMessage
import services.career.objects.*
import services.career.objects.apiTypes.*
import services.career.tables.CareerTable.CareerTable
import services.career.tables.RunnerTable.RunnerTable
import services.npc.api.PlanNpcTurnMessage
import services.skills.objects.SkillBook
import services.skills.tables.SkillBookTable.SkillBookTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Create a career and all participant records together. Each character appears exactly once. */
final case class StartCareerMessage(owner: UserId, request: StartCareerRequest) extends APIMessage[CareerView]:
  def plan(connection: Connection): IO[CareerView] =
    for
      data <- ReadCatalogMessage().plan(connection)
      chosen <- RuleViolation.expect(data.profiles.get(request.profileId), ErrorCode.NotFound, "Unknown profile.")
      uuid <- IO.blocking(UUID.randomUUID())
      id = CareerId(uuid.toString)
      seed = uuid.getLeastSignificantBits
      roster = data.profiles.values.toVector.groupBy(_.characterId).toVector.sortBy(_._1.value).zipWithIndex.map {
        case ((character, choices), index) =>
          val profile = if character == chosen.characterId then chosen
            else choices.sortBy(_.profileId.value).apply(Math.floorMod(seed ^ character.value, choices.size))
          RunnerRecord(RunnerId(index + 1), character, profile.profileId, profile.stats,
            profile.aptitudes, 100, 120, Vector.empty)
      }
      trainee = roster.find(_.characterId == chosen.characterId).get.runnerId
      plans <- PlanNpcTurnMessage(data,roster,trainee,1,seed).plan(connection)
      career = Career(id,owner,trainee,1,CareerStatus.Exploring,0,3,data.version,1,seed,plans,None,None,None)
      _ <- CareerTable.create(connection,career,chosen.profileId)
      books = roster.map { runner =>
        val exclusive = data.profiles(runner.profileId).uniqueVersions.takeRight(1)
        runner.runnerId -> SkillBook(exclusive,Map.empty)
      }
      _ <- RunnerTable.insertAll(connection,id,roster)
      _ <- SkillBookTable.saveAll(connection,id,books)
      view <- AssembleCareerMessage(career,data,roster,books.toMap,Vector.empty).plan(connection)
    yield view
