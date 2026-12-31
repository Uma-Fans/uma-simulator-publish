## Export a self-contained, animated example of the live starting gate.
extends SceneTree

const Gate := preload("res://game/main/racing/course/starting_gate.gd")
const BEAT := 0.73
const RELEASE := 3 * BEAT
const SWING := 0.16
const HIDDEN := Vector3.ONE * 0.0001

var model := Node3D.new()
var start := Animation.new()


func _initialize() -> void:
	_export.call_deferred()


func _export() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0].get_extension().to_lower() != "glb" or DisplayServer.get_name() == "headless":
		push_error("Use tools/walk/godot_offscreen.sh --script tools/backend/race/export_gate.gd -- <output.glb> on macOS. MultiMesh readback requires a renderer.")
		quit(1)
		return
	var gate := Gate.new()
	root.add_child(gate)
	gate.build(9, 1.0, 4, "Tokyo")
	gate.name = "Source"
	model.name = "StartingGate"
	model.rotation.y = PI
	root.add_child(model)
	start.length = RELEASE + SWING + 1.0
	_part("Gantry", _bake(gate), Transform3D.IDENTITY)
	var pair := [_bake(gate._leaves[0]), _bake(gate._leaves[1])]
	for i in gate._leaves.size():
		var side := i % 2
		var leaf := _part("Stall%02d_%s" % [1 + i / 2, "L" if side == 0 else "R"],
				pair[side], gate._leaves[i].transform)
		var track := start.add_track(Animation.TYPE_ROTATION_3D)
		start.track_set_path(track, model.get_path_to(leaf))
		start.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)
		# Sample the same quadratic ease-out as the live hinges.
		var swing := PI * 0.5 if side == 0 else -PI * 0.5
		for step in 11:
			var t := step / 10.0
			var angle := swing * (1.0 - (1.0 - t) * (1.0 - t))
			start.rotation_track_insert_key(track, RELEASE + t * SWING, Quaternion(Vector3.UP, angle))
		start.rotation_track_insert_key(track, start.length, Quaternion(Vector3.UP, swing))
	var lamps: Array[MeshInstance3D] = []
	var lettering := {}
	for node in gate.get_children():
		if node is Label3D:
			if not lettering.has(node.text):
				lettering[node.text] = _lettering(node)
			var face := "Front" if node.position.z < 0 else "Back"
			_part(face + "_" + node.text.replace("    ", "_"), lettering[node.text], node.transform)
		elif node is MeshInstance3D:
			lamps.append(node)
	# glTF can animate transforms but has no core animation channel for emission.
	# Swap closely fitted lenses with stepped scale keys, retaining the dark base.
	for count in [0, 3, 4]:
		gate.signal_lights(count)
		var lens: SphereMesh = lamps[0].mesh.duplicate()
		var paint: StandardMaterial3D = gate._lamps[0].duplicate()
		# glTF stores linear emission factors. Godot 4.8 applies an extra
		# linear-to-sRGB conversion when writing the emission channel.
		paint.emission = paint.emission.srgb_to_linear().srgb_to_linear()
		lens.material = paint
		for i in lamps.size():
			var lamp := _part("Signal%d_%d" % [i+1, count], lens, lamps[i].transform)
			if count == 0:
				lamp.scale *= 0.96
			else:
				_signal_track(lamp, i, count == 4)
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.owner = model
	var library := AnimationLibrary.new()
	library.add_animation("Start", start)
	player.add_animation_library("", library)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var err := document.append_from_scene(model, state)
	if err == OK:
		err = document.write_to_filesystem(state, args[0])
	if err != OK:
		push_error(error_string(err))
	else:
		print("Exported %s with %d animation tracks" % [args[0], start.get_track_count()])
	quit(0 if err == OK else 1)


func _part(title: String, mesh: Mesh, pose: Transform3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.transform = pose
	model.add_child(part)
	part.owner = model
	return part


func _bake(source: Node3D) -> ArrayMesh:
	var result := ArrayMesh.new()
	for node in source.get_children():
		if not node is MultiMeshInstance3D:
			continue
		var batch: MultiMesh = node.multimesh
		var groups := {}
		for i in batch.instance_count:
			var colour := batch.get_instance_color(i)
			if not groups.has(colour):
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[colour] = surface
			groups[colour].append_from(batch.mesh, 0, node.transform * batch.get_instance_transform(i))
		for colour: Color in groups:
			var paint: StandardMaterial3D = batch.mesh.material.duplicate()
			paint.vertex_color_use_as_albedo = false
			paint.albedo_color = colour
			groups[colour].set_material(paint)
			groups[colour].commit(result)
	return result


func _lettering(label: Label3D) -> TextMesh:
	var text := TextMesh.new()
	# Synthetic emboldening creates overlapping contours when triangulated.
	text.font = ThemeDB.fallback_font
	text.font_size = label.font_size
	text.pixel_size = label.pixel_size
	text.depth = 0.004
	text.text = label.text
	var paint := StandardMaterial3D.new()
	paint.albedo_color = label.modulate
	text.material = paint
	return text


func _signal_track(lamp: MeshInstance3D, index: int, green: bool) -> void:
	var size := lamp.scale
	lamp.scale = size if not green and index == 0 else HIDDEN
	var track := start.add_track(Animation.TYPE_SCALE_3D)
	start.track_set_path(track, model.get_path_to(lamp))
	start.track_set_interpolation_type(track, Animation.INTERPOLATION_NEAREST)
	start.scale_track_insert_key(track, 0.0, lamp.scale)
	if not green and index > 0:
		start.scale_track_insert_key(track, index * BEAT, size)
	start.scale_track_insert_key(track, RELEASE, size if green else HIDDEN)
	start.scale_track_insert_key(track, start.length, size if green else HIDDEN)
