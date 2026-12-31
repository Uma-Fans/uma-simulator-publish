package services.skills.routes

import services.skills.api.LearnSkillMessage
import services.skills.objects.apiTypes.*
import services.system.routes.Route

object SkillsRoutes:
  val apiMessages = List(
    Route.command[LearnSkillRequest, LearnSkillResponse, LearnSkillMessage](LearnSkillMessage.apply)
  )
