extends SceneTree

const Wardrobe := preload("res://game/main/player/wardrobe.gd")
const Gait := preload("res://game/main/animation/gait.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var wardrobe := Wardrobe.new()
	var roster_only := "--roster" in OS.get_cmdline_user_args()
	var count := 0
	var casual := 0
	for wearer in range(1001, 1150):
		var key: Variant = Wardrobe.IDS.find_key(str(wearer))
		if roster_only and key == null:
			continue
		var slug := str(key) if key else str(wearer)
		wardrobe.select_id(slug, str(wearer))
		for i in range(1, wardrobe.choices.size()):
			var model := wardrobe.variant(i)
			if not model:
				push_error(wardrobe.choices[i])
				quit(1)
				return
			root.add_child(model)
			wardrobe.remember(i)
			var gait := Gait.new()
			gait.bind(model, slug)
			var rig := gait.pose.rig
			var foot := rig.find_bone("Ankle_L")
			for speed in [2.0, 6.0, 10.5, 0.0]:
				var low := INF
				var high := -INF
				for frame in 46:
					gait.update(1.0 / 60.0, speed)
					var pos := rig.get_bone_global_pose(foot).origin
					low = minf(low, pos.z)
					high = maxf(high, pos.z)
				if speed > 0 and high - low < 0.10:
					push_error("No stride " + wardrobe.choices[i])
					quit(1)
					return
				for j in rig.get_bone_count():
					if not rig.get_bone_global_pose(j).is_finite():
						push_error("Invalid bone " + wardrobe.choices[i])
						quit(1)
						return
			if wardrobe.choices[i].ends_with("-90.glb"):
				casual += 1
			print("PASS ", wardrobe.choices[i].get_file(), " ", wardrobe.label())
			model.free()
			count += 1
	print("Pack: %d models, %d casual outfits" % [count, casual])
	var expected := 134 if roster_only else 295
	var expected_casual := 35 if roster_only else 147
	quit(0 if count == expected and casual == expected_casual else 1)
