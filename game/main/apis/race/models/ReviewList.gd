# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const RaceReview := preload("res://game/main/apis/race/models/RaceReview.gd")

var attempts: Array[RaceReview]


func _init(fields: Dictionary) -> void:
	for item: Variant in fields.get("attempts"):
		attempts.append(RaceReview.new(item))
	attempts.make_read_only()


func to_wire() -> Dictionary:
	return {
		"attempts": attempts.map(func(item: RaceReview) -> Dictionary: return item.to_wire()),
	}
