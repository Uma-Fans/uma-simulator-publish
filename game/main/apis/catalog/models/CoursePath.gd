# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const CoursePoint := preload("res://game/main/apis/catalog/models/CoursePoint.gd")

var courseId: int
var version: String
var width: float
var period: int
var points: Array[CoursePoint]


func _init(fields: Dictionary) -> void:
	courseId = int(fields.get("courseId"))
	version = fields.get("version")
	width = float(fields.get("width"))
	period = int(fields.get("period"))
	for item: Variant in fields.get("points"):
		points.append(CoursePoint.new(item))
	points.make_read_only()


func to_wire() -> Dictionary:
	return {
		"courseId": courseId,
		"version": version,
		"width": width,
		"period": period,
		"points": points.map(func(item: CoursePoint) -> Dictionary: return item.to_wire()),
	}
