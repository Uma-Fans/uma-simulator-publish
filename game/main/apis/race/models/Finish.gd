# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var runnerId: int
var seconds: float
var used: Array[int]


func _init(fields: Dictionary) -> void:
	runnerId = int(fields.get("runnerId"))
	seconds = float(fields.get("seconds"))
	for item: Variant in fields.get("used"):
		used.append(int(item))
	used.make_read_only()


func to_wire() -> Dictionary:
	return {
		"runnerId": runnerId,
		"seconds": seconds,
		"used": used.duplicate(),
	}


func did_finish() -> bool:
	return seconds >= 0.0
