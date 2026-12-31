# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var token: String
var name: String
var expires: int
var local: bool
var protocol: int
var catalogVersion: String
var issueDay: int
var dayRemainingMs: int


func _init(fields: Dictionary) -> void:
	token = fields.get("token")
	name = fields.get("name")
	expires = int(fields.get("expires"))
	local = fields.get("local")
	protocol = int(fields.get("protocol"))
	catalogVersion = fields.get("catalogVersion")
	issueDay = int(fields.get("issueDay"))
	dayRemainingMs = int(fields.get("dayRemainingMs"))
