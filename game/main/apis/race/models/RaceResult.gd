# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Finish := preload("res://game/main/apis/race/models/Finish.gd")

var attemptId: String
var courseId: int
var order: Array[Finish]
var ticks: int


func _init(fields: Dictionary) -> void:
	attemptId = fields.get("attemptId")
	courseId = int(fields.get("courseId"))
	for item: Variant in fields.get("order"):
		order.append(Finish.new(item))
	order.make_read_only()
	ticks = int(fields.get("ticks"))


func to_wire() -> Dictionary:
	return {
		"attemptId": attemptId,
		"courseId": courseId,
		"order": order.map(func(item: Finish) -> Dictionary: return item.to_wire()),
		"ticks": ticks,
	}
