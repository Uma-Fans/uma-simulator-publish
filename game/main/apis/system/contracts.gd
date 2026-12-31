# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TYPES = {
  "ApiError" : {
    "code" : "ErrorCode",
    "message" : "String"
  },
  "ErrorCode" : [
    "BadRequest",
    "Unauthorized",
    "Forbidden",
    "NotFound",
    "Conflict",
    "StaleRevision",
    "InvalidStage",
    "Unavailable",
    "InsufficientPoints",
    "InvalidEvidence",
    "Incompatible",
    "Busy",
    "Internal"
  ]
}
