# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var elapsedMs: int
var x: float
var y: float
var z: float


func _init(fields: Dictionary) -> void:
	elapsedMs = int(fields.get("elapsedMs"))
	x = float(fields.get("x"))
	y = float(fields.get("y"))
	z = float(fields.get("z"))


func to_wire() -> Dictionary:
	return {
		"elapsedMs": elapsedMs,
		"x": x,
		"y": y,
		"z": z,
	}
