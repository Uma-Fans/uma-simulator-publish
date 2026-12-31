# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var courseId: int
var venue: String
var length: int
var surface: String
var direction: String
var distance: String
var pathVersion: String


func _init(fields: Dictionary) -> void:
	courseId = int(fields.get("courseId"))
	venue = fields.get("venue")
	length = int(fields.get("length"))
	surface = fields.get("surface")
	direction = fields.get("direction")
	distance = fields.get("distance")
	pathVersion = fields.get("pathVersion")


func to_wire() -> Dictionary:
	return {
		"courseId": courseId,
		"venue": venue,
		"length": length,
		"surface": surface,
		"direction": direction,
		"distance": distance,
		"pathVersion": pathVersion,
	}
