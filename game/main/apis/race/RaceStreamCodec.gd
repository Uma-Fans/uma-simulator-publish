# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Wire := preload("res://game/main/apis/wire.gd")
const RaceInput := preload("res://game/main/apis/race/types/RaceInput.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")


static func control(sequence: int, pace: float, steering: float, effort: float) -> RaceInput:
	var raw := {"sequence": sequence, "pace": pace, "steering": steering, "effort": effort}
	return RaceInput.new(raw) if Wire.accepts_input("RaceInput", raw) else null


static func snapshot(data: Variant, attempt_id: String, expected: Array[int]) -> RaceSnapshot:
	if not Wire.accepts("RaceSnapshot", data) or data.attemptId != attempt_id:
		return null
	if not expected.is_empty():
		if expected.size() != data.field.size():
			return null
		for runner: Dictionary in data.field:
			if not expected.has(int(runner.runnerId)):
				return null
	return RaceSnapshot.new(data)
