# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var careers: Array


func _init(fields: Dictionary) -> void:
	careers = fields.get("careers")


const Model := preload("res://game/main/apis/career/models/CareerList.gd")


func typed() -> Model:
	return Model.new({"careers": careers})
