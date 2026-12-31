# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const CareerGoal := preload("res://game/main/apis/catalog/models/CareerGoal.gd")

var goal: CareerGoal
var position: int
var attemptId: String


func _init(fields: Dictionary) -> void:
	goal = CareerGoal.new(fields.get("goal"))
	position = int(fields.get("position"))
	attemptId = fields.get("attemptId")


func to_wire() -> Dictionary:
	return {
		"goal": goal.to_wire(),
		"position": position,
		"attemptId": attemptId,
	}
