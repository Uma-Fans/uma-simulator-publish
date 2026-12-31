# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Stats := preload("res://game/main/apis/catalog/models/Stats.gd")

var runnerId: int
var action: String
var activity: Variant
var success: bool
var gains: Stats
var points: int
var energy: int
var hints: Array[int]
var position: Variant


func _init(fields: Dictionary) -> void:
	runnerId = int(fields.get("runnerId"))
	action = fields.get("action")
	activity = fields.get("activity") if fields.get("activity") != null else null
	success = fields.get("success")
	gains = Stats.new(fields.get("gains"))
	points = int(fields.get("points"))
	energy = int(fields.get("energy"))
	for item: Variant in fields.get("hints"):
		hints.append(int(item))
	hints.make_read_only()
	position = int(fields.get("position")) if fields.get("position") != null else null


func to_wire() -> Dictionary:
	return {
		"runnerId": runnerId,
		"action": action,
		"activity": activity,
		"success": success,
		"gains": gains.to_wire(),
		"points": points,
		"energy": energy,
		"hints": hints.duplicate(),
		"position": position,
	}
