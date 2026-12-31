# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var courseId: int
var version: String
var width: float
var period: int
var points: Array


func _init(fields: Dictionary) -> void:
	courseId = int(fields.get("courseId"))
	version = fields.get("version")
	width = fields.get("width")
	period = int(fields.get("period"))
	points = fields.get("points")


const Model := preload("res://game/main/apis/catalog/models/CoursePath.gd")


func typed() -> Model:
	return Model.new({"courseId": courseId, "version": version, "width": width, "period": period, "points": points})
