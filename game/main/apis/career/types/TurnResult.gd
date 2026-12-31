# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var turn: int
var actions: Array
var race: Variant
var otherEvents: Array
var workout: Variant


func _init(fields: Dictionary) -> void:
	turn = int(fields.get("turn"))
	actions = fields.get("actions")
	race = fields.get("race")
	otherEvents = fields.get("otherEvents")
	workout = fields.get("workout")


const Model := preload("res://game/main/apis/career/models/TurnResult.gd")


func typed() -> Model:
	return Model.new({"turn": turn, "actions": actions, "race": race, "otherEvents": otherEvents, "workout": workout})
