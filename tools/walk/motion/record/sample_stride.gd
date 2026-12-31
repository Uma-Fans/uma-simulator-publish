## Export the fitted pose in model rest axes for tools/walk/motion/bake_motion.py.
## Use -- output.json [roster-slug] for authoring, or -- --roster folder
## for final fitted checks. No meshes or textures in the JSON.
extends SceneTree

const Travel := preload("res://game/main/player/stride_speed.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Roster := preload("res://game/main/player/character_roster.gd")


func _initialize() -> void:
	_sample.call_deferred()


func _sample() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--roster":
		var roster := Roster.discover()
		if roster.is_empty() or DirAccess.make_dir_recursive_absolute(args[1]) != OK:
			printerr("Check the installed roster and the output directory.")
			quit(1)
			return
		for slug in roster:
			if not _write(slug, args[1].path_join(slug + ".json"), true):
				quit(1)
				return
		print("Exported ", roster.size(), " fitted rigs")
		quit()
		return
	if args.size() not in [1, 2] or args[0] == "--roster":
		printerr("Specify output.json [slug] or --roster directory.")
		quit(1)
		return
	var slug := args[1] if args.size() == 2 else "special-week"
	quit(0 if _write(slug, args[0], false) else 1)


func _write(slug: String, path: String, fitted: bool) -> bool:
	var model := Roster.instantiate(slug)
	if not model:
		printerr("Missing rig ", slug)
		return false
	root.add_child(model)
	var gait := Gait.new()
	gait.apply_edits = fitted
	gait.bind(model)
	var clips := {}
	var paces := [2, 6, 10.5, 22]
	if fitted:
		paces.append(Travel.MAX_RUN_SPEED)
	for speed: float in paces:
		gait.speed = speed
		var rows := []
		for i in 49:
			gait.phase = i / 48.0
			gait.update(0.0, speed)
			var shift := gait.pose.shift
			var turns := {}
			for bone in gait.pose.turns:
				if gait.pose.rest.has(bone):
					var q := gait.pose.turns[bone]
					turns[bone] = [q.w, q.x, -q.z, q.y]
			var cloth := {}
			for name in gait.pose.offsets:
				var v := gait.pose.offsets[name]
				cloth[name] = [v.x, -v.z, v.y]
			rows.append({"shift": [shift.x, -shift.z, shift.y], "turns": turns, "cloth": cloth, "gathers": gait.pose.gathers.duplicate()})
		clips[str(speed)] = rows
	model.free()
	var output := FileAccess.open(path, FileAccess.WRITE)
	if output == null:
		printerr("Cannot open ", path)
		return false
	output.store_string(JSON.stringify({"slug": slug, "clips": clips, "fitted": fitted}))
	output.close()
	return true
