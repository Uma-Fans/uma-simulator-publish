## Keep the typed outcome and server code available after the socket closes.
extends RefCounted

const ErrorCode := preload("res://game/main/apis/system/models/ErrorCode.gd")

enum Kind { COMPLETED, CANCELLED, FAILED, TRANSPORT_FAILED }

var kind: Kind
var message: String
var code: ErrorCode.Value


func _init(reason: Kind, detail := "", error := ErrorCode.Value.UNAVAILABLE) -> void:
	kind = reason
	message = detail
	code = error


func code_label() -> String:
	if kind in [Kind.COMPLETED, Kind.CANCELLED]:
		return ""
	return ErrorCode.label(code)
