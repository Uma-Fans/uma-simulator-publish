# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const RaceResult := preload("res://game/main/apis/race/models/RaceResult.gd")

var turn: int
var status: String
var result: RaceResult
var pathVersion: String


func _init(fields: Dictionary) -> void:
	turn = int(fields.get("turn"))
	status = fields.get("status")
	result = RaceResult.new(fields.get("result"))
	pathVersion = fields.get("pathVersion")


func to_wire() -> Dictionary:
	return {
		"turn": turn,
		"status": status,
		"result": result.to_wire(),
		"pathVersion": pathVersion,
	}
