# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const RunnerSnapshot := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")

var attemptId: String
var tick: int
var accepted: int
var field: Array[RunnerSnapshot]
var finished: bool


func _init(fields: Dictionary) -> void:
	attemptId = fields.get("attemptId")
	tick = int(fields.get("tick"))
	accepted = int(fields.get("accepted"))
	for item: Variant in fields.get("field"):
		field.append(RunnerSnapshot.new(item))
	field.make_read_only()
	finished = fields.get("finished")


func to_wire() -> Dictionary:
	return {
		"attemptId": attemptId,
		"tick": tick,
		"accepted": accepted,
		"field": field.map(func(item: RunnerSnapshot) -> Dictionary: return item.to_wire()),
		"finished": finished,
	}
