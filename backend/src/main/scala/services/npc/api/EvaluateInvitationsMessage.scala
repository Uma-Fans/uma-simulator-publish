package services.npc.api

import cats.effect.IO
import cats.syntax.all.*
import java.sql.Connection
import services.career.objects.{Career,RunnerId,RunnerRecord}
import services.catalog.objects.{ActivityKind,Catalog}
import services.npc.objects.DecisionReason
import services.npc.objects.apiTypes.InvitationDecision
import services.npc.utils.Decisions
import services.system.api.{APIMessage,RuleViolation}
import services.system.objects.ErrorCode
import services.training.objects.Friendship

/** Preview and enrollment evaluate exactly the same rules against supplied facts. */
final case class EvaluateInvitationsMessage(career: Career, data: Catalog, activity: ActivityKind,
    candidates: Vector[RunnerId], roster: Vector[RunnerRecord], bonds: Vector[Friendship])
    extends APIMessage[Vector[InvitationDecision]]:
  def plan(connection: Connection): IO[Vector[InvitationDecision]] =
    candidates.traverse { id =>
      for
        plan <- RuleViolation.expect(career.plans.find(_.runnerId == id),ErrorCode.BadRequest,"Select a rival.")
        partner <- RuleViolation.expect(roster.find(_.runnerId == id),ErrorCode.NotFound,"Partner unavailable.")
        bond = bonds.find(b => Set(b.lower,b.higher) == Set(id,career.trainee)).fold(0)(_.level)
        reason = Decisions.invitation(plan,data.schedules(partner.characterId),career.turn,activity,bond)
      yield InvitationDecision(id,reason == DecisionReason.SharedGoal || reason == DecisionReason.Available,reason)
    }
