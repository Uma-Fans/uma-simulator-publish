# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TurnResult := preload("res://game/main/apis/career/models/TurnResult.gd")

var result: TurnResult
var revision: int
var score: float


func _init(fields: Dictionary) -> void:
	result = TurnResult.new(fields.get("result"))
	revision = int(fields.get("revision"))
	score = float(fields.get("score"))


func to_wire() -> Dictionary:
	return {
		"result": result.to_wire(),
		"revision": revision,
		"score": score,
	}
