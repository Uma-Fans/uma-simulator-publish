# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const RacePhase := preload("res://game/main/apis/race/models/RacePhase.gd")

var runnerId: int
var metres: float
var lane: float
var speed: float
var hp: float
var maxHp: float
var rank: int
var phase: RacePhase.Value
var spurt: bool
var blocked: bool
var active: Array[int]
var finishTime: Variant


func _init(fields: Dictionary) -> void:
	runnerId = int(fields.get("runnerId"))
	metres = float(fields.get("metres"))
	lane = float(fields.get("lane"))
	speed = float(fields.get("speed"))
	hp = float(fields.get("hp"))
	maxHp = float(fields.get("maxHp"))
	rank = int(fields.get("rank"))
	phase = RacePhase.parse(fields.get("phase"))
	spurt = fields.get("spurt")
	blocked = fields.get("blocked")
	for item: Variant in fields.get("active"):
		active.append(int(item))
	active.make_read_only()
	finishTime = float(fields.get("finishTime")) if fields.get("finishTime") != null else null


func to_wire() -> Dictionary:
	return {
		"runnerId": runnerId,
		"metres": metres,
		"lane": lane,
		"speed": speed,
		"hp": hp,
		"maxHp": maxHp,
		"rank": rank,
		"phase": RacePhase.label(phase),
		"spurt": spurt,
		"blocked": blocked,
		"active": active.duplicate(),
		"finishTime": finishTime,
	}
