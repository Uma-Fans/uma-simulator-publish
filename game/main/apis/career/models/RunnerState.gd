# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const CareerGoal := preload("res://game/main/apis/catalog/models/CareerGoal.gd")
const NpcPlan := preload("res://game/main/apis/npc/models/NpcPlan.gd")
const RunnerRecord := preload("res://game/main/apis/career/models/RunnerRecord.gd")
const SkillBook := preload("res://game/main/apis/skills/models/SkillBook.gd")

var record: RunnerRecord
var skills: SkillBook
var goal: CareerGoal
var friendship: int
var plan: NpcPlan


func _init(fields: Dictionary) -> void:
	record = RunnerRecord.new(fields.get("record"))
	skills = SkillBook.new(fields.get("skills"))
	goal = CareerGoal.new(fields.get("goal")) if fields.get("goal") != null else null
	friendship = int(fields.get("friendship"))
	plan = NpcPlan.new(fields.get("plan")) if fields.get("plan") != null else null


func to_wire() -> Dictionary:
	return {
		"record": record.to_wire(),
		"skills": skills.to_wire(),
		"goal": goal.to_wire() if goal != null else null,
		"friendship": friendship,
		"plan": plan.to_wire() if plan != null else null,
	}
