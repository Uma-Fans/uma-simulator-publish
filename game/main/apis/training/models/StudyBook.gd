# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const FieldPoint := preload("res://game/main/apis/training/models/FieldPoint.gd")

var title: String
var shelf: FieldPoint
var shelfId: String


func _init(fields: Dictionary) -> void:
	title = fields.get("title")
	shelf = FieldPoint.new(fields.get("shelf"))
	shelfId = fields.get("shelfId")


func to_wire() -> Dictionary:
	return {
		"title": title,
		"shelf": shelf.to_wire(),
		"shelfId": shelfId,
	}
