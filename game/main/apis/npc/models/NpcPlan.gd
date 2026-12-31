# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var runnerId: int
var action: String
var activity: Variant
var courseId: Variant
var reason: String


func _init(fields: Dictionary) -> void:
	runnerId = int(fields.get("runnerId"))
	action = fields.get("action")
	activity = fields.get("activity") if fields.get("activity") != null else null
	courseId = int(fields.get("courseId")) if fields.get("courseId") != null else null
	reason = fields.get("reason")


func to_wire() -> Dictionary:
	return {
		"runnerId": runnerId,
		"action": action,
		"activity": activity,
		"courseId": courseId,
		"reason": reason,
	}
