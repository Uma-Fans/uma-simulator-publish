# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const CareerSummary := preload("res://game/main/apis/career/models/CareerSummary.gd")

var careers: Array[CareerSummary]


func _init(fields: Dictionary) -> void:
	for item: Variant in fields.get("careers"):
		careers.append(CareerSummary.new(item))
	careers.make_read_only()


func to_wire() -> Dictionary:
	return {
		"careers": careers.map(func(item: CareerSummary) -> Dictionary: return item.to_wire()),
	}
