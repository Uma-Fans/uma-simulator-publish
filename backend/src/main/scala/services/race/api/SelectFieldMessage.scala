package services.race.api

import cats.effect.IO
import java.sql.Connection
import services.career.api.LoadCareerMessage
import services.account.objects.UserId
import services.career.objects.*
import services.catalog.api.GetCourseMessage
import services.race.objects.apiTypes.*
import services.race.utils.RaceDay
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** The same eligibility checks run before simulation and again under the command lock. */
final case class SelectFieldMessage(owner: UserId, request: StartRaceRequest) extends APIMessage[RaceSelection]:
  def plan(connection: Connection): IO[RaceSelection] =
    for
      snapshot <- LoadCareerMessage(owner, request.careerId, Some(request.expectedRevision)).plan(connection)
      c = snapshot.career
      _ <- RuleViolation.check(c.status == CareerStatus.Exploring, ErrorCode.InvalidStage, "Already committed.")
      goal = snapshot.goal
      _ <- RuleViolation.check(goal.forall(_.courseId == request.courseId), ErrorCode.InvalidStage,
        "Enter your required race today.")
      data = snapshot.data
      path <- GetCourseMessage(request.courseId,Some(c.version)).plan(connection)
      roster = snapshot.roster
      field = RaceDay.select(c,data.courses(path.courseId),roster)
      _ <- RuleViolation.check(field.size >= 2 && field.size <= 9, ErrorCode.Unavailable, "No place in this field.")
    yield RaceSelection(snapshot,path,field)
