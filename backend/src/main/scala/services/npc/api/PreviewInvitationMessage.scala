package services.npc.api

import cats.effect.IO
import java.sql.Connection
import services.career.api.LoadCareerMessage
import services.account.objects.UserId
import services.career.objects.CareerStatus
import services.npc.objects.apiTypes.*
import services.system.api.{APIMessage, RuleViolation}
import services.system.objects.ErrorCode
import services.training.tables.FriendshipTable.FriendshipTable

final case class PreviewInvitationMessage(owner: UserId, request: InvitationRequest)
    extends APIMessage[InvitationDecision]:
  def plan(connection: Connection): IO[InvitationDecision] =
    val id = request.partnerId
    for
      snapshot <- LoadCareerMessage(owner, request.careerId).plan(connection)
      c = snapshot.career
      data = snapshot.data
      _ <- RuleViolation.check(c.status == CareerStatus.Exploring && data.activities.exists(a =>
        a.kind == request.activity && a.facility == request.facility), ErrorCode.Unavailable, "Facility unavailable.")
      roster = snapshot.roster
      bonds <- FriendshipTable.all(connection,c.id)
      decisions <- EvaluateInvitationsMessage(c,data,request.activity,Vector(id),roster,bonds).plan(connection)
    yield decisions.head
