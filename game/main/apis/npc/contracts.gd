# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TYPES = {
  "DecisionReason" : [
    "Available",
    "SharedGoal",
    "Recovering",
    "RaceEntry",
    "RaceTomorrow",
    "OtherInterest",
    "Ineligible"
  ],
  "InvitationDecision" : {
    "partnerId" : "int",
    "accepted" : "bool",
    "reason" : "DecisionReason"
  },
  "InvitationRequest" : {
    "careerId" : "String",
    "partnerId" : "int",
    "activity" : "ActivityKind",
    "facility" : "String"
  },
  "NpcPlan" : {
    "runnerId" : "int",
    "action" : "ActionKind",
    "activity" : "?ActivityKind",
    "courseId" : "?int",
    "reason" : "DecisionReason"
  }
}
