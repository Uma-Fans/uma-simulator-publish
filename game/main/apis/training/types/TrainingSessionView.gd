# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var id: String
var mode: String
var activity: String
var participants: Array
var risk: int
var targets: Array
var progress: int
var grades: Array
var solutions: Array
var revision: int
var layoutVersion: int


func _init(fields: Dictionary) -> void:
	id = fields.get("id")
	mode = fields.get("mode")
	activity = fields.get("activity")
	participants = fields.get("participants")
	risk = int(fields.get("risk"))
	targets = fields.get("targets")
	progress = int(fields.get("progress"))
	grades = fields.get("grades")
	solutions = fields.get("solutions")
	revision = int(fields.get("revision"))
	layoutVersion = int(fields.get("layoutVersion"))


const Model := preload("res://game/main/apis/training/models/TrainingSessionView.gd")


func typed() -> Model:
	return Model.new({"id": id, "mode": mode, "activity": activity, "participants": participants, "risk": risk, "targets": targets, "progress": progress, "grades": grades, "solutions": solutions, "revision": revision, "layoutVersion": layoutVersion})
