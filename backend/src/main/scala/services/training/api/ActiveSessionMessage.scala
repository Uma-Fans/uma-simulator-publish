package services.training.api

import cats.effect.IO
import java.sql.Connection
import services.career.objects.{Career, CareerStatus}
import services.catalog.objects.venues.VenueCatalog
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode
import services.training.objects.{TrainingId, TrainingSession}
import services.training.utils.Drills
import services.training.tables.TrainingSessionTable.TrainingSessionTable

/** Check that evidence belongs to the turn and immutable participant reservation. */
final case class ActiveSessionMessage(career: Career, id: TrainingId, venues: VenueCatalog) extends APIMessage[TrainingSession]:
  def plan(connection: Connection): IO[TrainingSession] =
    for
      _ <- RuleViolation.check(career.status == CareerStatus.Training && career.session.contains(id),
        ErrorCode.InvalidStage,"This workout is no longer active.")
      found <- TrainingSessionTable.find(connection,career.id,id,venues)
      session <- IO.fromOption(found.filter(s => s.turn == career.turn && s.version == Drills.Version &&
        s.participants.headOption.contains(career.trainee) && s.risks.keySet == s.participants.toSet))(
        RuleViolation.incompatible("the active workout and participants"))
    yield session
