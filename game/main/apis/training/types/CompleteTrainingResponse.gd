# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var result: Dictionary
var revision: int
var score: float


func _init(fields: Dictionary) -> void:
	result = fields.get("result")
	revision = int(fields.get("revision"))
	score = fields.get("score")


const Model := preload("res://game/main/apis/training/models/CompleteTrainingResponse.gd")


func typed() -> Model:
	return Model.new({"result": result, "revision": revision, "score": score})
