package services.training.api

import cats.effect.IO
import java.sql.Connection
import services.catalog.api.ReadVenuesMessage
import services.career.objects.Career
import services.training.objects.apiTypes.TrainingSessionView
import services.training.objects.TrainingSession
import services.training.utils.Drills
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode

/** Only completed questions disclose their solutions. The fatigue seed is always private. */
final case class ViewSessionMessage(career: Career, updated: Option[TrainingSession] = None) extends APIMessage[TrainingSessionView]:
  def plan(connection: Connection): IO[TrainingSessionView] =
    for
      id <- RuleViolation.expect(career.session, ErrorCode.InvalidStage, "No active session.")
      venues <- ReadVenuesMessage().plan(connection)
      s <- updated.fold(ActiveSessionMessage(career,id,venues).plan(connection))(IO.pure)
      _ <- RuleViolation.check(s.id == id && s.turn == career.turn,ErrorCode.Conflict,"Workout changed.")
      results = Drills(venues.layouts(s.layoutVersion)).grades(s)
      solutions = s.answers.indices.take(results.size).map { i =>
        if i < s.priorGrades.size then "" else s.targets(i).books(s.answers(i)).title
      }.toVector
    yield TrainingSessionView(id,s.mode,s.activity,s.participants,s.risks(career.trainee),s.targets,
      results.size,results,solutions,career.revision,s.layoutVersion)
