# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var partnerId: int
var accepted: bool
var reason: String


func _init(fields: Dictionary) -> void:
	partnerId = int(fields.get("partnerId"))
	accepted = fields.get("accepted")
	reason = fields.get("reason")
