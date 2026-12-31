# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var careerId: String
var profileId: int
var turn: int
var status: String
var revision: int


func _init(fields: Dictionary) -> void:
	careerId = fields.get("careerId")
	profileId = int(fields.get("profileId"))
	turn = int(fields.get("turn"))
	status = fields.get("status")
	revision = int(fields.get("revision"))


func to_wire() -> Dictionary:
	return {
		"careerId": careerId,
		"profileId": profileId,
		"turn": turn,
		"status": status,
		"revision": revision,
	}
