# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var action: String
var elapsedMs: Variant
var grade: float


func _init(fields: Dictionary) -> void:
	action = fields.get("action")
	elapsedMs = int(fields.get("elapsedMs")) if fields.get("elapsedMs") != null else null
	grade = float(fields.get("grade"))


func to_wire() -> Dictionary:
	return {
		"action": action,
		"elapsedMs": elapsedMs,
		"grade": grade,
	}
