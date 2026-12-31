# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TYPES = {
  "LearnSkillRequest" : {
    "careerId" : "String",
    "expectedRevision" : "int",
    "requestId" : "String",
    "skillId" : "int"
  },
  "LearnSkillResponse" : {
    "skillId" : "int",
    "cost" : "int",
    "points" : "int",
    "revision" : "int"
  },
  "SkillBook" : {
    "learned" : "[]int",
    "hints" : "#int"
  },
  "SkillOffer" : {
    "skillId" : "int",
    "name" : "String",
    "cost" : "int",
    "hint" : "int",
    "learned" : "bool",
    "exclusive" : "bool",
    "description" : "String"
  }
}
