# Compare decoded parent rotations with UniMate's own global joint positions
# on the same display rig. Pass the default (canonical) CSV, without --span.
extends SceneTree

const CharacterRoster := preload("res://game/main/player/character_roster.gd")
const Pose := preload("res://game/main/animation/pose.gd")


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		printerr("Usage: check_take.gd -- <slug> <clip.json> <canonical.csv>")
		quit(1)
		return
	var model := CharacterRoster.instantiate(args[0])
	var csv := FileAccess.open(args[2], FileAccess.READ)
	var clip: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if not model or not csv or not clip is Dictionary:
		printerr("Missing model, landmarks or decoded clip")
		quit(1)
		return
	root.add_child(model)
	var pose := Pose.new()
	pose.bind(model)
	var scale: float = (pose.rest.Head.y - pose.rest.Ankle_L.y) / clip.span
	var header := csv.get_csv_line()
	var ids := PackedInt32Array()
	for name in clip.names:
		var index := pose.rig.find_bone(name)
		var column := 2 + 3 * ids.size()
		if index < 0 or header.size() <= column or header[column] != name + "_x_m":
			printerr("Mismatched skeleton or reference column at ", name)
			quit(1)
			return
		ids.append(index)

	var offset := Vector3.ZERO
	var worst := 0.0
	for i in clip.rotations.size():
		var row := csv.get_csv_line()
		if row.size() != header.size() or row[0].to_int() != i:
			printerr("Missing reference frame ", i)
			quit(1)
			return
		pose.begin()
		var hip: Array = clip.hip[i]
		pose.shift = Vector3(hip[0], hip[1], hip[2]) * scale
		for j in ids.size():
			var q: Array = clip.rotations[i][j]
			pose.turns[clip.names[j]] = Quaternion(q[0], q[1], q[2], q[3]).normalized()
		pose.apply()
		pose.rig.force_update_all_bone_transforms()
		for j in ids.size():
			var at := 2 + 3 * j
			var source := Vector3(float(row[at]), float(row[at + 1]), float(row[at + 2]))
			var actual := (pose.rig.global_transform * pose.rig.get_bone_global_pose(ids[j])).origin
			# The GLB origin includes the shoe height and has its own rest Z.
			if i == 0 and j == 0:
				offset = actual - source * scale
			worst = maxf(worst, actual.distance_to(offset + source * scale))
	print("%s, %d frames, %d joints, max error %.4f mm" % [
			args[0], clip.rotations.size(), ids.size(), worst * 1000.0])
	quit(0 if worst < 0.001 and clip.rotations.size() == 60 and ids.size() == 24 else 1)
