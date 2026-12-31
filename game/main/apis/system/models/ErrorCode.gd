# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Contracts := preload("res://game/main/apis/contracts.gd")

enum Value { BAD_REQUEST, UNAUTHORIZED, FORBIDDEN, NOT_FOUND, CONFLICT, STALE_REVISION, INVALID_STAGE, UNAVAILABLE, INSUFFICIENT_POINTS, INVALID_EVIDENCE, INCOMPATIBLE, BUSY, INTERNAL }
const LABELS := Contracts.TYPES.ErrorCode


static func parse(text: String) -> Value:
	return LABELS.find(text) as Value


static func label(value: Value) -> String:
	return LABELS[value]
