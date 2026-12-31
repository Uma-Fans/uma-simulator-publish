# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Aptitudes := preload("res://game/main/apis/catalog/models/Aptitudes.gd")
const Stats := preload("res://game/main/apis/catalog/models/Stats.gd")

var characterId: int
var profileId: int
var slug: String
var name: String
var stats: Stats
var growth: Stats
var aptitudes: Aptitudes
var offers: Array[int]
var uniqueVersions: Array[int]
var authored: bool


func _init(fields: Dictionary) -> void:
	characterId = int(fields.get("characterId"))
	profileId = int(fields.get("profileId"))
	slug = fields.get("slug")
	name = fields.get("name")
	stats = Stats.new(fields.get("stats"))
	growth = Stats.new(fields.get("growth"))
	aptitudes = Aptitudes.new(fields.get("aptitudes"))
	for item: Variant in fields.get("offers"):
		offers.append(int(item))
	offers.make_read_only()
	for item: Variant in fields.get("uniqueVersions"):
		uniqueVersions.append(int(item))
	uniqueVersions.make_read_only()
	authored = fields.get("authored")


func to_wire() -> Dictionary:
	return {
		"characterId": characterId,
		"profileId": profileId,
		"slug": slug,
		"name": name,
		"stats": stats.to_wire(),
		"growth": growth.to_wire(),
		"aptitudes": aptitudes.to_wire(),
		"offers": offers.duplicate(),
		"uniqueVersions": uniqueVersions.duplicate(),
		"authored": authored,
	}
