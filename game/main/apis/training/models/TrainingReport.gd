# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TrainingSplit := preload("res://game/main/apis/training/models/TrainingSplit.gd")

var mode: String
var score: float
var partners: Array[int]
var splits: Variant


func _init(fields: Dictionary) -> void:
	mode = fields.get("mode")
	score = float(fields.get("score"))
	for item: Variant in fields.get("partners"):
		partners.append(int(item))
	partners.make_read_only()
	if fields.get("splits") != null:
		var values: Array[TrainingSplit] = []
		splits = values
		for item: Variant in fields.get("splits"):
			splits.append(TrainingSplit.new(item))
		splits.make_read_only()


func to_wire() -> Dictionary:
	return {
		"mode": mode,
		"score": score,
		"partners": partners.duplicate(),
		"splits": splits.map(func(item: TrainingSplit) -> Dictionary: return item.to_wire()) if splits != null else null,
	}
