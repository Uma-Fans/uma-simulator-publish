# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var sequence: int
var pace: float
var steering: float
var effort: float


func _init(fields: Dictionary) -> void:
	sequence = int(fields.get("sequence"))
	pace = float(fields.get("pace"))
	steering = float(fields.get("steering"))
	effort = float(fields.get("effort"))


func to_wire() -> Dictionary:
	return {
		"sequence": sequence,
		"pace": pace,
		"steering": steering,
		"effort": effort,
	}
