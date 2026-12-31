# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Aptitudes := preload("res://game/main/apis/catalog/models/Aptitudes.gd")
const GoalProgress := preload("res://game/main/apis/career/models/GoalProgress.gd")
const Stats := preload("res://game/main/apis/catalog/models/Stats.gd")

var runnerId: int
var characterId: int
var profileId: int
var stats: Stats
var aptitudes: Aptitudes
var energy: int
var points: int
var goals: Array[GoalProgress]


func _init(fields: Dictionary) -> void:
	runnerId = int(fields.get("runnerId"))
	characterId = int(fields.get("characterId"))
	profileId = int(fields.get("profileId"))
	stats = Stats.new(fields.get("stats"))
	aptitudes = Aptitudes.new(fields.get("aptitudes"))
	energy = int(fields.get("energy"))
	points = int(fields.get("points"))
	for item: Variant in fields.get("goals"):
		goals.append(GoalProgress.new(item))
	goals.make_read_only()


func to_wire() -> Dictionary:
	return {
		"runnerId": runnerId,
		"characterId": characterId,
		"profileId": profileId,
		"stats": stats.to_wire(),
		"aptitudes": aptitudes.to_wire(),
		"energy": energy,
		"points": points,
		"goals": goals.map(func(item: GoalProgress) -> Dictionary: return item.to_wire()),
	}
