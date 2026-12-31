# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/npc/types/InvitationDecision.gd")
const ROUTE := "previewinvitation"
const REQUEST := "InvitationRequest"

var careerId: String
var partnerId: int
var activity: String
var facility: String


func _init(p_careerId: String, p_partnerId: int, p_activity: String, p_facility: String) -> void:
	careerId = p_careerId
	partnerId = p_partnerId
	activity = p_activity
	facility = p_facility


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "InvitationDecision", {"careerId": careerId, "partnerId": partnerId, "activity": activity, "facility": facility}, true, false)
	return Response.new(result) if result != null else null
