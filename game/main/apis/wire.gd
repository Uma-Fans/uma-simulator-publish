extends RefCounted

const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const Weather := preload("res://game/main/apis/race/models/Weather.gd")
const Contracts := preload("res://game/main/apis/contracts.gd")


# Request limits belong to Scala Wire. Responses such as the course list can be larger.
static func accepts_input(kind: String, value: Variant) -> bool:
	return _matches(kind, value, true)


static func accepts(kind: String, value: Variant) -> bool:
	return _matches(kind, value, false)


static func _matches(kind: String, value: Variant, is_input: bool) -> bool:
	if kind == "":
		return value is Dictionary and value.is_empty()
	if kind.begins_with("?"):
		return value == null or _matches(kind.substr(1), value, is_input)
	if kind.begins_with("[]"):
		if not value is Array or (is_input and value.size() > Contracts.MAX_INPUT_ITEMS):
			return false
		var element := kind.substr(2)
		for item: Variant in value:
			if not _matches(element, item, is_input):
				return false
		return true
	if kind.begins_with("#"):
		if not value is Dictionary or (is_input and value.size() > Contracts.MAX_INPUT_ITEMS):
			return false
		for key: Variant in value:
			if not _json_key(key) or not _matches(kind.substr(1), value[key], is_input):
				return false
		return true
	match kind:
		"String": return value is String
		"bool": return value is bool
		"float": return (value is float or value is int) and is_finite(float(value))
		"int", "int53":
			# Integers arrive as JSON numbers. Reject lossy values before conversion.
			if not (value is float or value is int) or not is_finite(float(value)):
				return false
			var low := -2147483648 if kind == "int" else -9007199254740991
			var high := 2147483647 if kind == "int" else 9007199254740991
			return value >= low and value <= high and value == int(value)
	var spec: Variant = Contracts.TYPES.get(kind)
	if spec is Array:
		if not value is String:
			return false
		if not is_input:
			return value in spec
		for label: String in spec:
			if label.nocasecmp_to(value) == 0:
				return true
		return false
	if not spec is Dictionary or not value is Dictionary:
		return false
	for key: String in spec:
		if not _matches(spec[key], value.get(key), is_input):
			return false
		if spec[key].begins_with("#") and kind + "." + key in Contracts.INT_MAP_KEYS:
			for id: String in value[key]:
				if not id.is_valid_int() or str(int(id)) != id or not _matches("int", int(id), false):
					return false
	for key: Variant in value:
		if not _json_key(key) or not spec.has(key):
			return false
	return _consistent(kind, value)


# Called only after the complete record and all children have passed shape validation.
static func _consistent(kind: String, data: Dictionary) -> bool:
	match kind:
		"Finish":
			return data.seconds == Limits.DNF or data.seconds >= 0.0
		"RaceResult":
			if data.order.is_empty() or data.order.size() > Limits.MAX_RUNNERS or data.ticks < 0 or data.ticks > Limits.MAX_TICKS:
				return false
			var classified := {}
			for line: Dictionary in data.order:
				if classified.has(int(line.runnerId)):
					return false
				classified[int(line.runnerId)] = true
		"RunnerSnapshot":
			return data.get("finishTime") == null or data.finishTime >= 0.0
		"RaceInput":
			for key: String in Limits.CONTROLS:
				var bounds: Vector2i = Limits.CONTROLS[key]
				if data[key] < bounds.x or data[key] > bounds.y:
					return false
		"RaceSnapshot", "RaceAttemptView":
			if data.field.is_empty() or data.field.size() > Limits.MAX_RUNNERS or data.tick < 0 or data.tick > Limits.MAX_TICKS:
				return false
			var ids := {}
			for i in data.field.size():
				var runner: Dictionary = data.field[i]
				if ids.has(int(runner.runnerId)) or (kind == "RaceSnapshot" and runner.rank != i + 1):
					return false
				ids[int(runner.runnerId)] = true
			if kind == "RaceSnapshot":
				return data.accepted >= -1 and data.accepted <= Limits.CONTROLS.sequence.y
			var result: Variant = data.get("result")
			if result != null:
				if result.attemptId != data.attemptId or result.courseId != data.courseId or result.order.size() != ids.size():
					return false
				for line: Dictionary in result.order:
					if not ids.has(int(line.runnerId)):
						return false
			return ids.has(int(data.controlled)) and int(data.weather) in Weather.Value.values() and int(data.season) in Limits.SEASONS
		"CareerView":
			var race: Variant = data.get("race")
			var training: Variant = data.get("session")
			if (data.status == "Training") != (training != null) or (data.status in ["Racing", "AwaitingRetry"]) != (race != null):
				return false
			if race != null and (race.controlled != data.trainee or (data.status == "AwaitingRetry") != (race.get("result") != null)):
				return false
			var roster := {}
			for state: Dictionary in data.runners:
				var id := int(state.record.runnerId)
				if roster.has(id):
					return false
				var planned: Variant = state.get("plan")
				var needs_plan: bool = id != int(data.trainee) and data.status not in ["Ended", "Champion"]
				if needs_plan != (planned != null) or (planned != null and planned.runnerId != id):
					return false
				roster[id] = true
			return roster.has(int(data.trainee)) and not data.goals.is_empty()
		"NpcPlan":
			var has_course := data.get("courseId") != null
			var has_activity := data.get("activity") != null
			match data.action:
				"Rest": return not has_course and not has_activity and data.reason == "Recovering"
				"Train": return not has_course and has_activity and data.reason == "Available"
				"Race": return has_course and not has_activity and data.reason == "RaceEntry"
			return false
	return true


# Property assignment creates StringName keys. JSON encodes them as strings.
static func _json_key(key: Variant) -> bool:
	return key is String or key is StringName
