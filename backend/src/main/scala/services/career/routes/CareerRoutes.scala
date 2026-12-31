package services.career.routes

import services.career.api.*
import services.career.objects.TurnResult
import services.race.objects.RaceResult
import services.career.objects.apiTypes.*
import services.system.routes.Route

object CareerRoutes:
  val apiMessages = List(
    Route.mine[CareerList, ListCareersMessage](ListCareersMessage.apply),
    Route.command[StartCareerRequest, CareerView, StartCareerMessage](StartCareerMessage.apply),
    Route.session[CareerRequest, CareerView, ResumeCareerMessage](ResumeCareerMessage.apply),
    Route.staged[CareerCommand,TurnResult,RestMessage,Vector[RaceResult]](
      PrepareRestMessage.apply)(RestMessage.apply)
  )
