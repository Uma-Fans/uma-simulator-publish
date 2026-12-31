extends RefCounted

const OPAQUE := preload("res://game/main/rendering/shaders/character.gdshader")
const ALPHA := preload("res://game/main/rendering/shaders/character_alpha.gdshader")
const ALPHA_PREPASS := preload("res://game/main/rendering/shaders/character_alpha_prepass.gdshader")
const RUNNERS := &"painted_runners"
const GarmentMask := preload("res://game/main/rendering/weather/runners/garment_mask.gd")
const DripTips := preload("res://game/main/rendering/weather/runners/drip_tips.gd")
const MOISTURE := &"_garment_weather"
const STRANDS := &"_strand_weather"


# Exercise the actual skinned vertex layouts and alpha passes once, before
# the first classmates enter view. Keep the studio and race worlds untouched.
static func prewarm(campus: Node3D, model: Node3D) -> void:
	# Resolve pending instance bounds after the campus has entered the
	# scenario, before a retire or a proximity query on the first walk.
	_sync_instances.call_deferred(campus)
	if not model or DisplayServer.get_name() == "headless":
		return
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not part.mesh is ArrayMesh or not part.skin or not part.mesh.get_surface_count():
			continue
		if not (part.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_BONES):
			continue
		var source := part.get_active_material(0) as ShaderMaterial
		if not source or source.shader not in [OPAQUE, ALPHA, ALPHA_PREPASS]:
			continue
		var main := campus.get_viewport()
		var stage := SubViewport.new()
		stage.size = Vector2i(32, 32)
		stage.world_3d = World3D.new()
		stage.world_3d.environment = campus.get_world_3d().environment
		stage.msaa_3d = main.msaa_3d
		stage.use_taa = main.use_taa or main.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2
		stage.render_target_update_mode = SubViewport.UPDATE_ONCE
		var camera := Camera3D.new()
		camera.position.z = 1.
		stage.add_child(camera)
		# Exercise the depth and local shadow passes in the isolated world.
		var sun := DirectionalLight3D.new()
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 2.
		sun.shadow_enabled = true
		stage.add_child(sun)
		var lamp := SpotLight3D.new()
		lamp.position.z = 1.
		lamp.shadow_enabled = true
		stage.positional_shadow_atlas_size = 256
		stage.add_child(lamp)
		var rig := Skeleton3D.new()
		rig.add_bone("Root")
		stage.add_child(rig)
		var sample := MeshInstance3D.new()
		sample.mesh = _warm_mesh(part.mesh, source)
		sample.skeleton = NodePath("..")
		rig.add_child(sample)
		campus.add_child(stage)
		RenderingServer.frame_post_draw.connect(stage.queue_free, CONNECT_ONE_SHOT)
		return


static func _sync_instances(campus: Node3D) -> void:
	if is_instance_valid(campus) and campus.is_inside_tree():
		RenderingServer.instances_cull_aabb(AABB(campus.global_position, Vector3.ONE),
				campus.get_world_3d().scenario)


static func _warm_mesh(mesh: ArrayMesh, source: ShaderMaterial) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var flags := mesh.surface_get_format(0)
	var vertices: int = arrays[Mesh.ARRAY_VERTEX].size()
	# Retain the current rig's attribute strides, using a single bone.
	for field in Mesh.ARRAY_INDEX:
		if arrays[field] != null:
			arrays[field].resize(3 * int(arrays[field].size() / float(vertices)))
	arrays[Mesh.ARRAY_BONES].fill(0)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var result := ArrayMesh.new()
	for row in 2:
		# Shared GLBs come with and without a final pair of extra UVs.
		flags &= ~(Mesh.ARRAY_FORMAT_CUSTOM1 | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		arrays[Mesh.ARRAY_CUSTOM1] = null
		if row == 1:
			flags |= Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
			arrays[Mesh.ARRAY_CUSTOM1] = PackedFloat32Array([0., 0., 0., 0., 0., 0.])
		for shader: Shader in [OPAQUE, ALPHA, ALPHA_PREPASS]:
			var i := result.get_surface_count()
			var p := Vector3(.4 * (i % 3 - 1), .4 * row - .2, 0.)
			arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([p + Vector3(-.15, -.15, 0.), p + Vector3(.15, -.15, 0.), p + Vector3(0., .15, 0.)])
			var material := ShaderMaterial.new()
			material.shader = shader
			material.set_shader_parameter("atlas", source.get_shader_parameter("atlas"))
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			result.surface_set_material(i, material)
	return result


static func apply(model: Node3D) -> void:
	# PackedScene meshes can also be in use by the portrait studio.
	var overrides: Array[ShaderMaterial] = []
	var garments: Array[ShaderMaterial] = []
	var strands: Array[ShaderMaterial] = []
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not part.mesh:
			continue
		for index in part.mesh.get_surface_count():
			var active := part.get_active_material(index)
			# An outfit can replace only a subset of the meshes on a live rig.
			if active is ShaderMaterial and active.shader in [OPAQUE, ALPHA, ALPHA_PREPASS]:
				overrides.append(active)
				if active.has_meta(&"_garment"):
					garments.append(active)
				elif active.has_meta(&"_tail"):
					strands.append(active)
				continue
			var source := active as StandardMaterial3D
			if not source or not source.albedo_texture:
				continue
			# Editor imports can mark _Alpha slots as plain alpha. Runtime
			# GLTFDocument loads the same slots with a depth prepass.
			var shader: Shader
			match source.transparency:
				BaseMaterial3D.TRANSPARENCY_DISABLED:
					shader = OPAQUE
				BaseMaterial3D.TRANSPARENCY_ALPHA:
					shader = ALPHA
				BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
					shader = ALPHA_PREPASS
				_:
					continue
			var slot := source.resource_name
			var face := "_face" in slot or "_eye" in slot or "_mayu" in slot
			var material := ShaderMaterial.new()
			material.shader = shader
			material.render_priority = source.render_priority
			material.set_shader_parameter("atlas", source.albedo_texture)
			material.set_shader_parameter("tint", source.albedo_color)
			material.set_shader_parameter("facial", face)
			var kind := DripTips.material_part(slot)
			if not face and kind in [DripTips.Part.HAIR, DripTips.Part.TAIL]:
				material.set_meta(&"_tail", kind == DripTips.Part.TAIL)
				strands.append(material)
			elif not face and kind == DripTips.Part.HEM and part.skin and part.mesh is ArrayMesh:
				var flags: int = part.mesh.surface_get_format(index)
				if flags & Mesh.ARRAY_FORMAT_BONES and flags & Mesh.ARRAY_FORMAT_WEIGHTS:
					material.set_meta(&"_garment", part)
					if flags & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:
						material.set_meta(&"_eight_weights", index)
					garments.append(material)
			part.set_surface_override_material(index, material)
			overrides.append(material)
	# When a second instance shares the imported mesh, Godot can still
	# query these overrides while freeing its children. Release them with the root.
	model.set_meta(&"_character_materials", overrides)
	model.set_meta(&"_garments", garments)
	model.set_meta(&"_strands", strands)
	if model.has_meta(MOISTURE):
		var moisture: Vector2 = model.get_meta(MOISTURE)
		var hair: Vector2 = model.get_meta(STRANDS, Vector2.ZERO)
		model.remove_meta(MOISTURE)
		model.remove_meta(STRANDS)
		set_weather(model, moisture, hair)
	if not model.is_in_group(RUNNERS):
		model.add_to_group(RUNNERS)
	if model.has_meta(&"_runner_light"):
		var light: Vector4 = model.get_meta(&"_runner_light")
		for override in overrides:
			override.set_shader_parameter("runner_light", light)


static func set_lighting(model: Node3D, value: Vector4) -> void:
	if model.get_meta(&"_runner_light", Vector4.ZERO).is_equal_approx(value):
		return
	for material: ShaderMaterial in model.get_meta(&"_character_materials"):
		material.set_shader_parameter("runner_light", value)
	model.set_meta(&"_runner_light", value)


static func set_weather(model: Node3D, value: Vector2, strands := Vector2.ZERO) -> void:
	var cloth_changed: bool = model.get_meta(MOISTURE, Vector2.ZERO) != value
	var strands_changed: bool = model.get_meta(STRANDS, Vector2.ZERO) != strands
	if not cloth_changed and not strands_changed:
		return
	if not model.has_meta(MOISTURE):
		var clear := set_weather.bind(model, Vector2.ZERO)
		if not model.tree_exiting.is_connected(clear):
			model.tree_exiting.connect(clear)
	model.set_meta(MOISTURE, value)
	model.set_meta(STRANDS, strands)
	if strands_changed:
		for material: ShaderMaterial in model.get_meta(&"_strands"):
			material.set_shader_parameter(&"strand_water", strands.y if material.get_meta(&"_tail") else strands.x)
	if not cloth_changed:
		return
	for material: ShaderMaterial in model.get_meta(&"_garments"):
		# Build at first exposure only. A cached walker keeps its mask
		# through park/unpark and never shares wetness with another actor.
		if not material.get_shader_parameter(&"fabric_mask"):
			var part := material.get_meta(&"_garment") as MeshInstance3D
			if not is_instance_valid(part) or value == Vector2.ZERO:
				continue
			var eight: int = material.get_meta(&"_eight_weights", -1)
			var mask := GarmentMask.for_mesh(part, eight)
			if not mask:
				continue
			material.set_shader_parameter(&"per_vertex_mask", eight >= 0)
			material.set_shader_parameter(&"fabric_mask", mask)
		material.set_shader_parameter(&"garment_weather", value)
