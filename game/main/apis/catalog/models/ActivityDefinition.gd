# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Stats := preload("res://game/main/apis/catalog/models/Stats.gd")

var kind: String
var facility: String
var base: Stats
var points: int
var energy: int


func _init(fields: Dictionary) -> void:
	kind = fields.get("kind")
	facility = fields.get("facility")
	base = Stats.new(fields.get("base"))
	points = int(fields.get("points"))
	energy = int(fields.get("energy"))


func to_wire() -> Dictionary:
	return {
		"kind": kind,
		"facility": facility,
		"base": base.to_wire(),
		"points": points,
		"energy": energy,
	}
