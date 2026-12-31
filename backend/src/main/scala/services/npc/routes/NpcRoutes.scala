package services.npc.routes

import services.npc.api.PreviewInvitationMessage
import services.npc.objects.apiTypes.*
import services.system.routes.Route

object NpcRoutes:
  val apiMessages = List(
    Route.session[InvitationRequest, InvitationDecision, PreviewInvitationMessage](PreviewInvitationMessage.apply)
  )
