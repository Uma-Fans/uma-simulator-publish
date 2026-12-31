# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var skillId: int
var cost: int
var points: int
var revision: int


func _init(fields: Dictionary) -> void:
	skillId = int(fields.get("skillId"))
	cost = int(fields.get("cost"))
	points = int(fields.get("points"))
	revision = int(fields.get("revision"))
