# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var attempts: Array


func _init(fields: Dictionary) -> void:
	attempts = fields.get("attempts")


const Model := preload("res://game/main/apis/race/models/ReviewList.gd")


func typed() -> Model:
	return Model.new({"attempts": attempts})
