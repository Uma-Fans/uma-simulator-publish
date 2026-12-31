# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var speed: int
var stamina: int
var power: int
var guts: int
var wit: int


func _init(fields: Dictionary) -> void:
	speed = int(fields.get("speed"))
	stamina = int(fields.get("stamina"))
	power = int(fields.get("power"))
	guts = int(fields.get("guts"))
	wit = int(fields.get("wit"))


func to_wire() -> Dictionary:
	return {
		"speed": speed,
		"stamina": stamina,
		"power": power,
		"guts": guts,
		"wit": wit,
	}
