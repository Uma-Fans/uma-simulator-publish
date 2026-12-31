# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TYPES = {
  "AcceptLossRequest" : {
    "careerId" : "String",
    "expectedRevision" : "int",
    "requestId" : "String",
    "attemptId" : "String"
  },
  "AttemptStatus" : [
    "Pending",
    "Finished",
    "Superseded"
  ],
  "Condition" : [
    "Firm",
    "Good",
    "Soft",
    "Heavy"
  ],
  "Finish" : {
    "runnerId" : "int",
    "seconds" : "float",
    "used" : "[]int"
  },
  "Phase" : [
    "Early",
    "Middle",
    "Late",
    "Final"
  ],
  "RaceAttemptView" : {
    "attemptId" : "String",
    "courseId" : "int",
    "pathVersion" : "String",
    "field" : "[]RaceEntry",
    "controlled" : "int",
    "goal" : "?CareerGoal",
    "result" : "?RaceResult",
    "revision" : "int",
    "tick" : "int",
    "condition" : "Condition",
    "season" : "int",
    "weather" : "int"
  },
  "RaceEntry" : {
    "runnerId" : "int",
    "profileId" : "int",
    "style" : "Style",
    "stats" : "Stats",
    "aptitudes" : "Aptitudes",
    "skills" : "[]int"
  },
  "RaceHistoryRequest" : {
    "careerId" : "String",
    "attemptId" : "String"
  },
  "RaceInput" : {
    "sequence" : "int",
    "pace" : "float",
    "steering" : "float",
    "effort" : "float"
  },
  "RaceResult" : {
    "attemptId" : "String",
    "courseId" : "int",
    "order" : "[]Finish",
    "ticks" : "int"
  },
  "RaceReview" : {
    "turn" : "int",
    "status" : "AttemptStatus",
    "result" : "RaceResult",
    "pathVersion" : "String"
  },
  "RaceSnapshot" : {
    "attemptId" : "String",
    "tick" : "int",
    "accepted" : "int",
    "field" : "[]RunnerSnapshot",
    "finished" : "bool"
  },
  "ReviewList" : {
    "attempts" : "[]RaceReview"
  },
  "RunnerSnapshot" : {
    "runnerId" : "int",
    "metres" : "float",
    "lane" : "float",
    "speed" : "float",
    "hp" : "float",
    "maxHp" : "float",
    "rank" : "int",
    "phase" : "Phase",
    "spurt" : "bool",
    "blocked" : "bool",
    "active" : "[]int",
    "finishTime" : "?float"
  },
  "StartRaceRequest" : {
    "careerId" : "String",
    "expectedRevision" : "int",
    "requestId" : "String",
    "courseId" : "int",
    "style" : "Style"
  }
}
