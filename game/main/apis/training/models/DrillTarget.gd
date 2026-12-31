# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const FieldPoint := preload("res://game/main/apis/training/models/FieldPoint.gd")
const StudyBook := preload("res://game/main/apis/training/models/StudyBook.gd")

var action: String
var start: FieldPoint
var finish: FieldPoint
var radius: float
var parMs: int
var prompt: String
var books: Array[StudyBook]
var startId: String
var finishId: String


func _init(fields: Dictionary) -> void:
	action = fields.get("action")
	start = FieldPoint.new(fields.get("start"))
	finish = FieldPoint.new(fields.get("finish"))
	radius = float(fields.get("radius"))
	parMs = int(fields.get("parMs"))
	prompt = fields.get("prompt")
	for item: Variant in fields.get("books"):
		books.append(StudyBook.new(item))
	books.make_read_only()
	startId = fields.get("startId")
	finishId = fields.get("finishId")


func to_wire() -> Dictionary:
	return {
		"action": action,
		"start": start.to_wire(),
		"finish": finish.to_wire(),
		"radius": radius,
		"parMs": parMs,
		"prompt": prompt,
		"books": books.map(func(item: StudyBook) -> Dictionary: return item.to_wire()),
		"startId": startId,
		"finishId": finishId,
	}
