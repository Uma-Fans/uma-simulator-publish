package services.training.api

import cats.effect.IO
import cats.syntax.all.*
import java.sql.Connection
import java.util.UUID
import services.career.api.state.SaveCareerMessage
import services.career.api.LoadCareerMessage
import services.account.objects.UserId
import services.career.objects.*
import services.catalog.api.ReadVenuesMessage
import services.npc.api.EvaluateInvitationsMessage
import services.training.tables.FriendshipTable.FriendshipTable
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode
import services.training.objects.*
import services.training.objects.apiTypes.*
import services.training.tables.TrainingSessionTable.TrainingSessionTable
import services.training.utils.{Drills, FieldCourses, TrainingRewards}

/** Recheck invitations, freeze mode and roster and commit the challenge without advancing the turn. */
final case class BeginTrainingMessage(owner: UserId, request: BeginTrainingRequest)
    extends APIMessage[TrainingSessionView]:
  def plan(connection: Connection): IO[TrainingSessionView] =
    val q = request
    for
      snapshot <- LoadCareerMessage(owner,q.careerId,Some(q.expectedRevision)).plan(connection)
      c = snapshot.career
      goal = snapshot.goal
      _ <- RuleViolation.check(c.status == CareerStatus.Exploring && goal.isEmpty, ErrorCode.InvalidStage,
        "Finish your current activity or required race first.")
      data = snapshot.data
      _ <- RuleViolation.check(data.activities.exists(d => d.kind == q.activity && d.facility == q.facility),
        ErrorCode.BadRequest,"Select the correct facility.")
      venues <- ReadVenuesMessage().plan(connection)
      _ <- RuleViolation.check(q.mode != TrainingMode.Manual || q.expectedLayoutVersion.contains(venues.current),
        ErrorCode.Incompatible,"Campus layout changed. Update the game before starting manual training.")
      group = c.trainee +: q.partners
      _ <- RuleViolation.check(group.distinct == group && group.size <= 4, ErrorCode.BadRequest,
        "Invite up to three different partners.")
      roster = snapshot.roster
      bonds <- FriendshipTable.all(connection,c.id)
      decisions <- EvaluateInvitationsMessage(c,data,q.activity,q.partners,roster,bonds).plan(connection)
      _ <- decisions.traverse_(d => RuleViolation.check(d.accepted,ErrorCode.Unavailable,
        s"Partner unavailable (${d.reason}). Refresh invitations."))
      risks = roster.filter(r => group.contains(r.runnerId))
        .map(r => r.runnerId -> TrainingRewards.risk(r.energy,q.activity)).toMap
      id <- IO.blocking(TrainingId(UUID.randomUUID().toString))
      seed <- IO.blocking(UUID.randomUUID().getLeastSignificantBits)
      now <- IO.realTime.map(_.toMillis)
      drill = if q.mode == TrainingMode.Manual then FieldCourses.challenge(q.activity,seed,venues.layouts(venues.current))
        else (Vector.empty[DrillTarget],Vector.empty[Int])
      session = TrainingSession(id,c.turn,q.activity,q.mode,group,risks,seed,now,drill._1,drill._2,Vector.empty,
        Drills.Version,Vector.empty,venues.current)
      _ <- TrainingSessionTable.start(connection,c.id,session)
      next <- SaveCareerMessage(c.copy(status = CareerStatus.Training, session = Some(id))).plan(connection)
      view <- ViewSessionMessage(next,Some(session)).plan(connection)
    yield view
