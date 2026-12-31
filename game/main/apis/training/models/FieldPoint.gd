# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var x: float
var z: float


func _init(fields: Dictionary) -> void:
	x = float(fields.get("x"))
	z = float(fields.get("z"))


func to_wire() -> Dictionary:
	return {
		"x": x,
		"z": z,
	}
