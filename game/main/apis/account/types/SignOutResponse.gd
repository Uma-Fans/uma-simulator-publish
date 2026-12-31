# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var signedOut: bool


func _init(fields: Dictionary) -> void:
	signedOut = fields.get("signedOut")
