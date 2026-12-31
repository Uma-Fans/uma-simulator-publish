package services.training.routes

import services.race.objects.RaceResult
import services.system.routes.Route
import services.training.api.*
import services.training.objects.apiTypes.*

object TrainingRoutes:
  val apiMessages = List(
    Route.command[BeginTrainingRequest,TrainingSessionView,BeginTrainingMessage](BeginTrainingMessage.apply),
    Route.command[CheckpointRequest,TrainingSessionView,CheckpointTrainingMessage](CheckpointTrainingMessage.apply),
    Route.staged[CompleteTrainingRequest,CompleteTrainingResponse,CompleteTrainingMessage,Vector[RaceResult]](
      PrepareTrainingMessage.apply)(CompleteTrainingMessage.apply)
  )
