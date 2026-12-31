# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TYPES = {
  "SignInRequest" : {
    "name" : "String",
    "secret" : "String",
    "register" : "bool"
  },
  "SignInResponse" : {
    "token" : "String",
    "name" : "String",
    "expires" : "int53",
    "local" : "bool",
    "protocol" : "int",
    "catalogVersion" : "String",
    "issueDay" : "int",
    "dayRemainingMs" : "int"
  },
  "SignOutResponse" : {
    "signedOut" : "bool"
  }
}
