# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const DrillPoint := preload("res://game/main/apis/training/models/DrillPoint.gd")
const FieldPoint := preload("res://game/main/apis/training/models/FieldPoint.gd")

var trace: Array[DrillPoint]
var book: FieldPoint
var objectId: String


func _init(fields: Dictionary) -> void:
	for item: Variant in fields.get("trace"):
		trace.append(DrillPoint.new(item))
	trace.make_read_only()
	book = FieldPoint.new(fields.get("book")) if fields.get("book") != null else null
	objectId = fields.get("objectId")


func to_wire() -> Dictionary:
	return {
		"trace": trace.map(func(item: DrillPoint) -> Dictionary: return item.to_wire()),
		"book": book.to_wire() if book != null else null,
		"objectId": objectId,
	}
