# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

var learned: Array[int]
var hints: Dictionary[int, int]


func _init(fields: Dictionary) -> void:
	for item: Variant in fields.get("learned"):
		learned.append(int(item))
	learned.make_read_only()
	for id: String in fields.get("hints"):
		hints[int(id)] = int(fields.get("hints")[id])
	hints.make_read_only()


func to_wire() -> Dictionary:
	var encoded_hints := {}
	for id in hints:
		encoded_hints[str(id)] = hints[id]
	return {
		"learned": learned.duplicate(),
		"hints": encoded_hints,
	}
