# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var careerId: String
var trainee: int
var turn: int
var status: String
var revision: int
var retries: int
var runners: Array
var offers: Array
var training: Array
var goals: Array
var session: Variant
var race: Variant
var latest: Variant
var catalogVersion: String
var rulesVersion: int


func _init(fields: Dictionary) -> void:
	careerId = fields.get("careerId")
	trainee = int(fields.get("trainee"))
	turn = int(fields.get("turn"))
	status = fields.get("status")
	revision = int(fields.get("revision"))
	retries = int(fields.get("retries"))
	runners = fields.get("runners")
	offers = fields.get("offers")
	training = fields.get("training")
	goals = fields.get("goals")
	session = fields.get("session")
	race = fields.get("race")
	latest = fields.get("latest")
	catalogVersion = fields.get("catalogVersion")
	rulesVersion = int(fields.get("rulesVersion"))


const Model := preload("res://game/main/apis/career/models/CareerView.gd")


func typed() -> Model:
	return Model.new({"careerId": careerId, "trainee": trainee, "turn": turn, "status": status, "revision": revision, "retries": retries, "runners": runners, "offers": offers, "training": training, "goals": goals, "session": session, "race": race, "latest": latest, "catalogVersion": catalogVersion, "rulesVersion": rulesVersion})
