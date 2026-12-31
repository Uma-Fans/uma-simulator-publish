# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/training/types/TrainingSessionView.gd")
const ROUTE := "begintraining"
const REQUEST := "BeginTrainingRequest"

var careerId: String
var expectedRevision: int
var requestId: String
var activity: String
var facility: String
var mode: String
var partners: Array
var expectedLayoutVersion: Variant


func _init(p_careerId: String, p_expectedRevision: int, p_requestId: String, p_activity: String, p_facility: String, p_mode: String, p_partners: Array, p_expectedLayoutVersion: Variant) -> void:
	careerId = p_careerId
	expectedRevision = p_expectedRevision
	requestId = p_requestId
	activity = p_activity
	facility = p_facility
	mode = p_mode
	partners = p_partners
	expectedLayoutVersion = p_expectedLayoutVersion


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "TrainingSessionView", {"careerId": careerId, "expectedRevision": expectedRevision, "requestId": requestId, "activity": activity, "facility": facility, "mode": mode, "partners": partners, "expectedLayoutVersion": expectedLayoutVersion}, true, true)
	return Response.new(result) if result != null else null
