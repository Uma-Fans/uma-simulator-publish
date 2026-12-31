# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var skillId: int
var name: String
var cost: int
var hint: int
var learned: bool
var exclusive: bool
var description: String


func _init(fields: Dictionary) -> void:
	skillId = int(fields.get("skillId"))
	name = fields.get("name")
	cost = int(fields.get("cost"))
	hint = int(fields.get("hint"))
	learned = fields.get("learned")
	exclusive = fields.get("exclusive")
	description = fields.get("description")


func to_wire() -> Dictionary:
	return {
		"skillId": skillId,
		"name": name,
		"cost": cost,
		"hint": hint,
		"learned": learned,
		"exclusive": exclusive,
		"description": description,
	}
