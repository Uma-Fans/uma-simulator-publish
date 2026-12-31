extends RefCounted

const Assets := preload("res://game/main/player/character_assets.gd")

var tracks: Dictionary[String, Array] = {}
var _fps: float


func _init(action: String, channels: Array, first: int, last: int, fps: float) -> void:
	var path := Assets.motion_path(action)
	_fps = fps
	if FileAccess.file_exists(path) and not _read(path, channels, first, last):
		tracks.clear()
		push_warning("Invalid motion layer %s. Keeping the procedural pose." % path)


func rotation(bone: String, seconds: float) -> Quaternion:
	var keys := tracks[bone]
	var frame := clampf(seconds * _fps, 0.0, keys.size() - 1)
	var i := floori(frame)
	return keys[i].slerp(keys[mini(i + 1, keys.size() - 1)], frame - i)


# Decode only the approved channels. Never copy the generated trajectory or
# let extra contacts in a longer take trigger gameplay events.
func _read(path: String, channels: Array, first: int, last: int) -> bool:
	if first < 0 or last < first or _fps <= 0.0:
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("fps") != _fps or not data.get("names") is Array:
		return false
	var frames: Variant = data.get("rotations")
	if not frames is Array or frames.size() <= last:
		return false
	for bone in channels:
		var index: int = data.names.find(bone)
		if index < 0:
			return false
		tracks[bone] = []
		for i in range(first, last + 1):
			if not frames[i] is Array or frames[i].size() <= index:
				return false
			var q: Variant = frames[i][index]
			if not q is Array or q.size() != 4:
				return false
			for value in q:
				if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(value):
					return false
			var key_rotation := Quaternion(q[0], q[1], q[2], q[3])
			if not is_equal_approx(key_rotation.length(), 1.0):
				return false
			tracks[bone].append(key_rotation.normalized())
	return true
