# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const DrillTarget := preload("res://game/main/apis/training/models/DrillTarget.gd")

var id: String
var mode: String
var activity: String
var participants: Array[int]
var risk: int
var targets: Array[DrillTarget]
var progress: int
var grades: Array[float]
var solutions: Array[String]
var revision: int
var layoutVersion: int


func _init(fields: Dictionary) -> void:
	id = fields.get("id")
	mode = fields.get("mode")
	activity = fields.get("activity")
	for item: Variant in fields.get("participants"):
		participants.append(int(item))
	participants.make_read_only()
	risk = int(fields.get("risk"))
	for item: Variant in fields.get("targets"):
		targets.append(DrillTarget.new(item))
	targets.make_read_only()
	progress = int(fields.get("progress"))
	for item: Variant in fields.get("grades"):
		grades.append(float(item))
	grades.make_read_only()
	for item: Variant in fields.get("solutions"):
		solutions.append(item)
	solutions.make_read_only()
	revision = int(fields.get("revision"))
	layoutVersion = int(fields.get("layoutVersion"))


func to_wire() -> Dictionary:
	return {
		"id": id,
		"mode": mode,
		"activity": activity,
		"participants": participants.duplicate(),
		"risk": risk,
		"targets": targets.map(func(item: DrillTarget) -> Dictionary: return item.to_wire()),
		"progress": progress,
		"grades": grades.duplicate(),
		"solutions": solutions.duplicate(),
		"revision": revision,
		"layoutVersion": layoutVersion,
	}
