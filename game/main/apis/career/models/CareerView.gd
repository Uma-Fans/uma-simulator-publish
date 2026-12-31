# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const CareerGoal := preload("res://game/main/apis/catalog/models/CareerGoal.gd")
const RaceAttemptView := preload("res://game/main/apis/race/models/RaceAttemptView.gd")
const RunnerState := preload("res://game/main/apis/career/models/RunnerState.gd")
const SkillOffer := preload("res://game/main/apis/skills/models/SkillOffer.gd")
const TrainingPreview := preload("res://game/main/apis/training/models/TrainingPreview.gd")
const TrainingSessionView := preload("res://game/main/apis/training/models/TrainingSessionView.gd")
const TurnResult := preload("res://game/main/apis/career/models/TurnResult.gd")

var careerId: String
var trainee: int
var turn: int
var status: String
var revision: int
var retries: int
var runners: Array[RunnerState]
var offers: Array[SkillOffer]
var training: Array[TrainingPreview]
var goals: Array[CareerGoal]
var session: TrainingSessionView
var race: RaceAttemptView
var latest: TurnResult
var catalogVersion: String
var rulesVersion: int


func _init(fields: Dictionary) -> void:
	careerId = fields.get("careerId")
	trainee = int(fields.get("trainee"))
	turn = int(fields.get("turn"))
	status = fields.get("status")
	revision = int(fields.get("revision"))
	retries = int(fields.get("retries"))
	for item: Variant in fields.get("runners"):
		runners.append(RunnerState.new(item))
	runners.make_read_only()
	for item: Variant in fields.get("offers"):
		offers.append(SkillOffer.new(item))
	offers.make_read_only()
	for item: Variant in fields.get("training"):
		training.append(TrainingPreview.new(item))
	training.make_read_only()
	for item: Variant in fields.get("goals"):
		goals.append(CareerGoal.new(item))
	goals.make_read_only()
	session = TrainingSessionView.new(fields.get("session")) if fields.get("session") != null else null
	race = RaceAttemptView.new(fields.get("race")) if fields.get("race") != null else null
	latest = TurnResult.new(fields.get("latest")) if fields.get("latest") != null else null
	catalogVersion = fields.get("catalogVersion")
	rulesVersion = int(fields.get("rulesVersion"))


func to_wire() -> Dictionary:
	return {
		"careerId": careerId,
		"trainee": trainee,
		"turn": turn,
		"status": status,
		"revision": revision,
		"retries": retries,
		"runners": runners.map(func(item: RunnerState) -> Dictionary: return item.to_wire()),
		"offers": offers.map(func(item: SkillOffer) -> Dictionary: return item.to_wire()),
		"training": training.map(func(item: TrainingPreview) -> Dictionary: return item.to_wire()),
		"goals": goals.map(func(item: CareerGoal) -> Dictionary: return item.to_wire()),
		"session": session.to_wire() if session != null else null,
		"race": race.to_wire() if race != null else null,
		"latest": latest.to_wire() if latest != null else null,
		"catalogVersion": catalogVersion,
		"rulesVersion": rulesVersion,
	}
