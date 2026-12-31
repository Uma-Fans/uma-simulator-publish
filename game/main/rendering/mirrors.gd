# One off-axis reflection camera, shared by the indoor mirror walls.
extends Node3D

const CampusLamps := preload("res://game/main/rendering/campus_lamps.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const REFLECTION_LAYER := 1 << 19
const MIRROR_SHADER := preload("res://game/main/rendering/shaders/mirror.gdshader")

var _walls: Array[MeshInstance3D] = []
var _active: MeshInstance3D
var _material: ShaderMaterial
var _target: SubViewport
var _reflection: Camera3D
var _tier := 0
var _elapsed := 0.
var update_count := 0


func set_quality(tier: int) -> void:
	if tier == _tier:
		return
	_tier = tier
	if _active:
		_resize_target()
		_elapsed = 1.



func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var map := $"../Campus".get_child(0)
	var names: PackedStringArray = map.get_meta("material_names")
	for part in map.get_children():
		if not part is MeshInstance3D:
			continue
		var source: String = part.get_meta("source_name")
		# Front directions in Godot axes. Only read the small subset of
		# assemblies containing mirrors, never the full campus geometry.
		if source.begins_with("Dance studio • silvered wall"):
			_extract(part, names.find("Athletics • Rehearsal • silvered mirror"), Vector3.BACK)
		elif source.begins_with("Practice wings • acoustic slats"):
			_extract(part, names.find("Studio • silver backing"), Vector3.BACK)
		elif source.begins_with("Tailoring mirror") or source.begins_with("Mirrors and four washbasins"):
			_extract(part, names.find("Gallery • plate mirror"), part.basis.z)
		elif source.begins_with("Gallery • lobby signs, lockers and mirrors"):
			_extract(part, names.find("Dressing • silver mirror"),
					Vector3.LEFT if source.ends_with(".001") else Vector3.RIGHT, true)
	process_priority = 50


func _extract(part: MeshInstance3D, row: int, normal: Vector3, team_rooms := false) -> void:
	var arrays := part.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var frame := Basis.looking_at(normal)
	var to_plane := Transform3D(frame.inverse(), Vector3.ZERO) * part.transform
	var panels := {}
	var front := INF
	for i in range(0, indices.size(), 3):
		if roundi(uv[indices[i]].x) != row:
			continue
		var a := to_plane * points[indices[i]]
		var b := to_plane * points[indices[i+1]]
		var c := to_plane * points[indices[i+2]]
		if absf(a.z - b.z) + absf(a.z - c.z) > 0.0001:
			continue
		# Camera looks down local -Z. The front face has the smallest Z.
		front = minf(front, a.z)
		# Three changing rooms at 10.5 m spacing share one mesh in each wing.
		var group := roundi((absf(a.x) - 53.91) / 10.5) if team_rooms else 0
		if not panels.has(group):
			panels[group] = []
		panels[group].append_array([a, b, c])
	for group in panels.values():
		var vertices := PackedVector3Array()
		for point: Vector3 in group:
			if absf(point.z - front) < 0.0002:
				vertices.append(point)
		if vertices.is_empty():
			continue
		var bounds := AABB(vertices[0], Vector3.ZERO)
		for point in vertices:
			bounds = bounds.expand(point)
		var center := bounds.get_center()
		for i in vertices.size():
			vertices[i] -= center
		var surface := []
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX] = vertices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
		var wall := MeshInstance3D.new()
		wall.mesh = mesh
		# A sightline through the changing room door crosses the entire court.
		wall.set_meta("reflection_depth", 38.0 if team_rooms else 21.0)
		wall.transform = Transform3D(frame, frame * center + normal * 0.001)
		wall.layers = REFLECTION_LAYER
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.hide()
		add_child(wall)
		_walls.append(wall)


func _create_target() -> void:
	_target = SubViewport.new()
	if Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL:
		_target.positional_shadow_atlas_size = 512
	CampusLamps.configure_shadows(_target)
	_target.use_hdr_2d = true
	_target.use_occlusion_culling = false # Blocks behind the wall would occlude the room.
	add_child(_target)
	_reflection = Camera3D.new()
	_reflection.cull_mask &= ~REFLECTION_LAYER
	# Sample linear light. Apply AgX and exposure only in the player's viewport.
	var env: Environment = $"../Daylight".environment.duplicate()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = false
	env.glow_enabled = false
	env.ssr_enabled = false
	env.ssil_enabled = false
	env.ssao_enabled = false
	_reflection.environment = env
	_target.add_child(_reflection)


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d() if not get_viewport().disable_3d else null
	var nearest: MeshInstance3D
	var best := INF
	if eye and eye.projection != Camera3D.PROJECTION_ORTHOGONAL:
		for wall in _walls:
			var local := wall.to_local(eye.global_position)
			# A small exit band keeps the same panel around the edge.
			# Back faces and a camera turned away still retire immediately.
			var keep := .15 if wall == _active else 0.
			var score := -local.z - keep
			if local.z >= -0.04 or score >= minf(best, 18.) or absf(local.y) > 2.25 + keep:
				continue
			var width := wall.get_aabb().size.x
			if absf(local.x) > width * 0.5 + 2.5 + keep or (width < 6.0 and score > 5.0):
				continue
			var box := wall.global_transform * wall.get_aabb()
			var visible_wall := true
			for plane in eye.get_frustum():
				if plane.distance_to(box.get_support(-plane.normal)) > keep:
					visible_wall = false
					break
			if visible_wall:
				best = score
				nearest = wall
	if nearest != _active:
		if _active:
			_active.hide()
			_active.material_override = null
			_target.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_active = nearest
		if _active:
			_activate()
	if not _active:
		return
	if _tier == 0:
		_target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		var interval := 1. / (45. if _tier == 1 else 30.)
		_elapsed += delta
		if _elapsed < interval:
			return
		_elapsed = fmod(_elapsed, interval)
		_target.render_target_update_mode = SubViewport.UPDATE_ONCE
	update_count += 1
	# The sky is shared. Follow the changing scalar light settings as well,
	# leaving exposure and glow to the main camera.
	var scene: Environment = $"../Daylight".environment
	var reflection := _reflection.environment
	reflection.ambient_light_color = scene.ambient_light_color
	reflection.ambient_light_energy = scene.ambient_light_energy
	reflection.fog_light_color = scene.fog_light_color
	reflection.fog_light_energy = scene.fog_light_energy
	reflection.fog_density = scene.fog_density
	reflection.fog_aerial_perspective = scene.fog_aerial_perspective
	var pos := _active.to_local(eye.global_position)
	pos.z = -pos.z
	_reflection.global_transform = Transform3D(_active.global_basis, _active.to_global(pos))
	# Project the reflected eye onto the actual panel edges, clipping just
	# past the backing so the wall itself cannot fill the reflected image.
	var clip := pos.z + 0.006
	var frustum_scale := clip / pos.z
	_reflection.set_frustum(_active.get_aabb().size.y * frustum_scale,
			-Vector2(pos.x, pos.y) * frustum_scale, clip, clip + float(_active.get_meta("reflection_depth")))


func _activate() -> void:
	if not _target:
		_create_target()
		_material = ShaderMaterial.new()
		_material.shader = MIRROR_SHADER
		_material.set_shader_parameter("reflection", _target.get_texture())
	var size := _active.get_aabb().size
	_resize_target()
	_elapsed = 1.
	_material.set_shader_parameter("extent", Vector2(size.x, size.y))
	_active.material_override = _material
	_active.show()


func _resize_target() -> void:
	var size := _active.get_aabb().size
	var scale_tier := 2 if Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL else _tier
	var pixels: float = minf(1600. / size.x, 448. / size.y) * [1., .75, .5][scale_tier]
	var desired := Vector2i(roundi(size.x * pixels), roundi(size.y * pixels))
	if _target.size != desired:
		_target.size = desired
