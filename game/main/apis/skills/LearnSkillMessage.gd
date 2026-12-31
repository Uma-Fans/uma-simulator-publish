# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/skills/types/LearnSkillResponse.gd")
const ROUTE := "learnskill"
const REQUEST := "LearnSkillRequest"

var careerId: String
var expectedRevision: int
var requestId: String
var skillId: int


func _init(p_careerId: String, p_expectedRevision: int, p_requestId: String, p_skillId: int) -> void:
	careerId = p_careerId
	expectedRevision = p_expectedRevision
	requestId = p_requestId
	skillId = p_skillId


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "LearnSkillResponse", {"careerId": careerId, "expectedRevision": expectedRevision, "requestId": requestId, "skillId": skillId}, true, true)
	return Response.new(result) if result != null else null
