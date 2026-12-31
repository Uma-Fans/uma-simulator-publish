# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var attemptId: String
var courseId: int
var pathVersion: String
var field: Array
var controlled: int
var goal: Variant
var result: Variant
var revision: int
var tick: int
var condition: String
var season: int
var weather: int


func _init(fields: Dictionary) -> void:
	attemptId = fields.get("attemptId")
	courseId = int(fields.get("courseId"))
	pathVersion = fields.get("pathVersion")
	field = fields.get("field")
	controlled = int(fields.get("controlled"))
	goal = fields.get("goal")
	result = fields.get("result")
	revision = int(fields.get("revision"))
	tick = int(fields.get("tick"))
	condition = fields.get("condition")
	season = int(fields.get("season"))
	weather = int(fields.get("weather"))


const Model := preload("res://game/main/apis/race/models/RaceAttemptView.gd")


func typed() -> Model:
	return Model.new({"attemptId": attemptId, "courseId": courseId, "pathVersion": pathVersion, "field": field, "controlled": controlled, "goal": goal, "result": result, "revision": revision, "tick": tick, "condition": condition, "season": season, "weather": weather})
