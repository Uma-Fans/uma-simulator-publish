# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const ActionResult := preload("res://game/main/apis/career/models/ActionResult.gd")
const RaceResult := preload("res://game/main/apis/race/models/RaceResult.gd")
const TrainingReport := preload("res://game/main/apis/training/models/TrainingReport.gd")

var turn: int
var actions: Array[ActionResult]
var race: RaceResult
var otherEvents: Array[RaceResult]
var workout: TrainingReport


func _init(fields: Dictionary) -> void:
	turn = int(fields.get("turn"))
	for item: Variant in fields.get("actions"):
		actions.append(ActionResult.new(item))
	actions.make_read_only()
	race = RaceResult.new(fields.get("race")) if fields.get("race") != null else null
	for item: Variant in fields.get("otherEvents"):
		otherEvents.append(RaceResult.new(item))
	otherEvents.make_read_only()
	workout = TrainingReport.new(fields.get("workout")) if fields.get("workout") != null else null


func to_wire() -> Dictionary:
	return {
		"turn": turn,
		"actions": actions.map(func(item: ActionResult) -> Dictionary: return item.to_wire()),
		"race": race.to_wire() if race != null else null,
		"otherEvents": otherEvents.map(func(item: RaceResult) -> Dictionary: return item.to_wire()),
		"workout": workout.to_wire() if workout != null else null,
	}
