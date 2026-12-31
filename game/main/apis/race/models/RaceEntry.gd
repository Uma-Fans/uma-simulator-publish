# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Aptitudes := preload("res://game/main/apis/catalog/models/Aptitudes.gd")
const Stats := preload("res://game/main/apis/catalog/models/Stats.gd")

var runnerId: int
var profileId: int
var style: String
var stats: Stats
var aptitudes: Aptitudes
var skills: Array[int]


func _init(fields: Dictionary) -> void:
	runnerId = int(fields.get("runnerId"))
	profileId = int(fields.get("profileId"))
	style = fields.get("style")
	stats = Stats.new(fields.get("stats"))
	aptitudes = Aptitudes.new(fields.get("aptitudes"))
	for item: Variant in fields.get("skills"):
		skills.append(int(item))
	skills.make_read_only()


func to_wire() -> Dictionary:
	return {
		"runnerId": runnerId,
		"profileId": profileId,
		"style": style,
		"stats": stats.to_wire(),
		"aptitudes": aptitudes.to_wire(),
		"skills": skills.duplicate(),
	}
