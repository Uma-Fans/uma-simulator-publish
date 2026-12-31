# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TYPES = {
  "ActionKind" : [
    "Train",
    "Rest",
    "Race"
  ],
  "ActionResult" : {
    "runnerId" : "int",
    "action" : "ActionKind",
    "activity" : "?ActivityKind",
    "success" : "bool",
    "gains" : "Stats",
    "points" : "int",
    "energy" : "int",
    "hints" : "[]int",
    "position" : "?int"
  },
  "CareerCommand" : {
    "careerId" : "String",
    "expectedRevision" : "int",
    "requestId" : "String"
  },
  "CareerList" : {
    "careers" : "[]CareerSummary"
  },
  "CareerRequest" : {
    "careerId" : "String"
  },
  "CareerStatus" : [
    "Exploring",
    "Training",
    "Racing",
    "AwaitingRetry",
    "Champion",
    "Ended"
  ],
  "CareerSummary" : {
    "careerId" : "String",
    "profileId" : "int",
    "turn" : "int",
    "status" : "CareerStatus",
    "revision" : "int"
  },
  "CareerView" : {
    "careerId" : "String",
    "trainee" : "int",
    "turn" : "int",
    "status" : "CareerStatus",
    "revision" : "int",
    "retries" : "int",
    "runners" : "[]RunnerState",
    "offers" : "[]SkillOffer",
    "training" : "[]TrainingPreview",
    "goals" : "[]CareerGoal",
    "session" : "?TrainingSessionView",
    "race" : "?RaceAttemptView",
    "latest" : "?TurnResult",
    "catalogVersion" : "String",
    "rulesVersion" : "int"
  },
  "GoalProgress" : {
    "goal" : "CareerGoal",
    "position" : "int",
    "attemptId" : "String"
  },
  "RetryRequest" : {
    "careerId" : "String",
    "expectedRevision" : "int",
    "requestId" : "String",
    "attemptId" : "String",
    "style" : "Style"
  },
  "RunnerRecord" : {
    "runnerId" : "int",
    "characterId" : "int",
    "profileId" : "int",
    "stats" : "Stats",
    "aptitudes" : "Aptitudes",
    "energy" : "int",
    "points" : "int",
    "goals" : "[]GoalProgress"
  },
  "RunnerState" : {
    "record" : "RunnerRecord",
    "skills" : "SkillBook",
    "goal" : "?CareerGoal",
    "friendship" : "int",
    "plan" : "?NpcPlan"
  },
  "StartCareerRequest" : {
    "profileId" : "int",
    "requestId" : "String"
  },
  "TurnResult" : {
    "turn" : "int",
    "actions" : "[]ActionResult",
    "race" : "?RaceResult",
    "otherEvents" : "[]RaceResult",
    "workout" : "?TrainingReport"
  }
}
