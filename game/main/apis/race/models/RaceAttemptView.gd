# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const CareerGoal := preload("res://game/main/apis/catalog/models/CareerGoal.gd")
const RaceEntry := preload("res://game/main/apis/race/models/RaceEntry.gd")
const RaceResult := preload("res://game/main/apis/race/models/RaceResult.gd")
const Weather := preload("res://game/main/apis/race/models/Weather.gd")

var attemptId: String
var courseId: int
var pathVersion: String
var field: Array[RaceEntry]
var controlled: int
var goal: CareerGoal
var result: RaceResult
var revision: int
var tick: int
var condition: String
var season: int
var weather: Weather.Value


func _init(fields: Dictionary) -> void:
	attemptId = fields.get("attemptId")
	courseId = int(fields.get("courseId"))
	pathVersion = fields.get("pathVersion")
	for item: Variant in fields.get("field"):
		field.append(RaceEntry.new(item))
	field.make_read_only()
	controlled = int(fields.get("controlled"))
	goal = CareerGoal.new(fields.get("goal")) if fields.get("goal") != null else null
	result = RaceResult.new(fields.get("result")) if fields.get("result") != null else null
	revision = int(fields.get("revision"))
	tick = int(fields.get("tick"))
	condition = fields.get("condition")
	season = int(fields.get("season"))
	weather = int(fields.get("weather")) as Weather.Value


func to_wire() -> Dictionary:
	return {
		"attemptId": attemptId,
		"courseId": courseId,
		"pathVersion": pathVersion,
		"field": field.map(func(item: RaceEntry) -> Dictionary: return item.to_wire()),
		"controlled": controlled,
		"goal": goal.to_wire() if goal != null else null,
		"result": result.to_wire() if result != null else null,
		"revision": revision,
		"tick": tick,
		"condition": condition,
		"season": season,
		"weather": weather,
	}
