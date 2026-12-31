# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Stats := preload("res://game/main/apis/catalog/models/Stats.gd")

var activity: String
var risk: int
var standard: Stats
var points: int
var energy: int


func _init(fields: Dictionary) -> void:
	activity = fields.get("activity")
	risk = int(fields.get("risk"))
	standard = Stats.new(fields.get("standard"))
	points = int(fields.get("points"))
	energy = int(fields.get("energy"))


func to_wire() -> Dictionary:
	return {
		"activity": activity,
		"risk": risk,
		"standard": standard.to_wire(),
		"points": points,
		"energy": energy,
	}
