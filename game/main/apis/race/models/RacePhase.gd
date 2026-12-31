# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Contracts := preload("res://game/main/apis/contracts.gd")

enum Value { EARLY, MIDDLE, LATE, FINAL }
const LABELS := Contracts.TYPES.Phase


static func parse(text: String) -> Value:
	return LABELS.find(text) as Value


static func label(value: Value) -> String:
	return LABELS[value]
