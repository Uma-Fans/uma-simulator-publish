# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var turn: int
var courseId: int
var top: int
var stage: String


func _init(fields: Dictionary) -> void:
	turn = int(fields.get("turn"))
	courseId = int(fields.get("courseId"))
	top = int(fields.get("top"))
	stage = fields.get("stage")


func to_wire() -> Dictionary:
	return {
		"turn": turn,
		"courseId": courseId,
		"top": top,
		"stage": stage,
	}
