# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var metres: float
var x: float
var y: float
var z: float
var yaw: float
var curvature: float
var surface: String


func _init(fields: Dictionary) -> void:
	metres = float(fields.get("metres"))
	x = float(fields.get("x"))
	y = float(fields.get("y"))
	z = float(fields.get("z"))
	yaw = float(fields.get("yaw"))
	curvature = float(fields.get("curvature"))
	surface = fields.get("surface")


func to_wire() -> Dictionary:
	return {
		"metres": metres,
		"x": x,
		"y": y,
		"z": z,
		"yaw": yaw,
		"curvature": curvature,
		"surface": surface,
	}
