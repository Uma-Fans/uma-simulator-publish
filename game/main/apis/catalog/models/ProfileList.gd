# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const ActivityDefinition := preload("res://game/main/apis/catalog/models/ActivityDefinition.gd")
const CourseSummary := preload("res://game/main/apis/catalog/models/CourseSummary.gd")
const StartingProfile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")

var version: String
var profiles: Array[StartingProfile]
var activities: Array[ActivityDefinition]
var courses: Array[CourseSummary]
var skillNames: Dictionary[int, String]


func _init(fields: Dictionary) -> void:
	version = fields.get("version")
	for item: Variant in fields.get("profiles"):
		profiles.append(StartingProfile.new(item))
	profiles.make_read_only()
	for item: Variant in fields.get("activities"):
		activities.append(ActivityDefinition.new(item))
	activities.make_read_only()
	for item: Variant in fields.get("courses"):
		courses.append(CourseSummary.new(item))
	courses.make_read_only()
	for id: String in fields.get("skillNames"):
		skillNames[int(id)] = fields.get("skillNames")[id]
	skillNames.make_read_only()


func to_wire() -> Dictionary:
	var encoded_skillNames := {}
	for id in skillNames:
		encoded_skillNames[str(id)] = skillNames[id]
	return {
		"version": version,
		"profiles": profiles.map(func(item: StartingProfile) -> Dictionary: return item.to_wire()),
		"activities": activities.map(func(item: ActivityDefinition) -> Dictionary: return item.to_wire()),
		"courses": courses.map(func(item: CourseSummary) -> Dictionary: return item.to_wire()),
		"skillNames": encoded_skillNames,
	}
