# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TYPES = {
  "BeginTrainingRequest" : {
    "careerId" : "String",
    "expectedRevision" : "int",
    "requestId" : "String",
    "activity" : "ActivityKind",
    "facility" : "String",
    "mode" : "TrainingMode",
    "partners" : "[]int",
    "expectedLayoutVersion" : "?int"
  },
  "CheckpointRequest" : {
    "careerId" : "String",
    "expectedRevision" : "int",
    "requestId" : "String",
    "sessionId" : "String",
    "index" : "int",
    "sample" : "DrillSample"
  },
  "CompleteTrainingRequest" : {
    "careerId" : "String",
    "expectedRevision" : "int",
    "requestId" : "String",
    "sessionId" : "String",
    "samples" : "[]DrillSample"
  },
  "CompleteTrainingResponse" : {
    "result" : "TurnResult",
    "revision" : "int",
    "score" : "float"
  },
  "DrillAction" : [
    "Run",
    "Hurdle",
    "Swim",
    "Ride",
    "Shoot",
    "Read"
  ],
  "DrillPoint" : {
    "elapsedMs" : "int",
    "x" : "float",
    "y" : "float",
    "z" : "float"
  },
  "DrillSample" : {
    "trace" : "[]DrillPoint",
    "book" : "?FieldPoint",
    "objectId" : "String"
  },
  "DrillTarget" : {
    "action" : "DrillAction",
    "start" : "FieldPoint",
    "finish" : "FieldPoint",
    "radius" : "float",
    "parMs" : "int",
    "prompt" : "String",
    "books" : "[]StudyBook",
    "startId" : "String",
    "finishId" : "String"
  },
  "FieldPoint" : {
    "x" : "float",
    "z" : "float"
  },
  "StudyBook" : {
    "title" : "String",
    "shelf" : "FieldPoint",
    "shelfId" : "String"
  },
  "TrainingMode" : [
    "Manual",
    "Automatic"
  ],
  "TrainingPreview" : {
    "activity" : "ActivityKind",
    "risk" : "int",
    "standard" : "Stats",
    "points" : "int",
    "energy" : "int"
  },
  "TrainingReport" : {
    "mode" : "TrainingMode",
    "score" : "float",
    "partners" : "[]int",
    "splits" : "?[]TrainingSplit"
  },
  "TrainingSessionView" : {
    "id" : "String",
    "mode" : "TrainingMode",
    "activity" : "ActivityKind",
    "participants" : "[]int",
    "risk" : "int",
    "targets" : "[]DrillTarget",
    "progress" : "int",
    "grades" : "[]float",
    "solutions" : "[]String",
    "revision" : "int",
    "layoutVersion" : "int"
  },
  "TrainingSplit" : {
    "action" : "DrillAction",
    "elapsedMs" : "?int",
    "grade" : "float"
  }
}
