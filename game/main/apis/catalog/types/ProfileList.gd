# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var version: String
var profiles: Array
var activities: Array
var courses: Array
var skillNames: Dictionary


func _init(fields: Dictionary) -> void:
	version = fields.get("version")
	profiles = fields.get("profiles")
	activities = fields.get("activities")
	courses = fields.get("courses")
	skillNames = fields.get("skillNames")


const Model := preload("res://game/main/apis/catalog/models/ProfileList.gd")


func typed() -> Model:
	return Model.new({"version": version, "profiles": profiles, "activities": activities, "courses": courses, "skillNames": skillNames})
