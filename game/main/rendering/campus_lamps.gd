## Offsets in each packed mesh's local frame, at the centre of its diffuser.
## A single mesh can be placed under several source names across the school.
extends RefCounted

const LANTERNS := {
	"Hexagonal garden light": Vector3(0, 3.811, 0),
	"Gate • lantern": Vector3(0, .477, 0),
	"Avenue • lantern": Vector3(0, .477, 0),
	"Path lanterns": Vector3(0, 3.589, 0),
	"Street lantern   /   outreach": Vector3(0, 6.641, 2.194),
	"Town   /   Arc Lamp": Vector3(0, 3.783, 0),
	"Louvred promenade lamp": Vector3(0, 1.23, 0),
}

# Reserve layer 18 for objects that receive the light but don't block
# a downlight. They remain visible to cameras and cast sun / moon shadows.
const LAMP_TRANSPARENT := 1 << 17
const FOLIAGE := preload("res://game/main/rendering/shaders/canopy.gdshader")
const BLADES := preload("res://game/main/rendering/shaders/moving.gdshader")
const WATER := preload("res://game/main/rendering/shaders/glass.gdshader")
const ARCADE := "Blue arcade   /   seams and flush lanterns"

var lamps: Array[SpotLight3D] = []
var floodlights: Array[SpotLight3D] = []
var strength := 0.0
var _power: Dictionary[SpotLight3D, float] = {}
var _tunnel: Dictionary[SpotLight3D, Vector2] = {}
var _pendants: Array[Light3D] = []
var _window_bounce: Dictionary[SpotLight3D, float] = {}
var _louvres: MultiMeshInstance3D
var _local: Array[Fixture] = []
var _eye := Vector3.INF
var _quality := 0
var _radii := PackedFloat32Array()
var _near: Array[Fixture] = []
var _limit := 1.


# The static campus is already in world coordinates at registration. Preserve
# authored fades so that changing tiers repeatedly never compounds a reduction.
class Fixture:
	var light: Light3D
	var position: Vector3
	var fade: Vector2
	var scale := 1.
	var floor_center := INF
	var weight := 1.

	func _init(node: Light3D) -> void:
		light = node
		position = node.global_position
		fade = Vector2(node.distance_fade_begin, node.distance_fade_length)
		if _school_block(position):
			floor_center = (floorf(position.y / 4.55) + .5) * 4.55

	static func _school_block(p: Vector3) -> bool:
		return (p.z > -134. and p.z < -116. and absf(p.x) < 36.4
				or p.z >= -158. and p.z <= -134. and absf(p.x) < 6.4)

	func set_radius(factor: float) -> void:
		if is_equal_approx(scale, factor):
			return
		scale = factor
		light.distance_fade_begin = fade.x * factor
		light.distance_fade_shadow = light.distance_fade_begin
		light.distance_fade_length = fade.y * factor


func set_quality(tier: int) -> void:
	if _local.is_empty():
		for light in _pendants:
			if not light is SpotLight3D or not _tunnel.has(light):
				_local.append(Fixture.new(light))
		for light in _power:
			_local.append(Fixture.new(light))
	_quality = tier
	_eye = Vector3.INF
	_limit = 1.
	for fixture in _local:
		fixture.set_radius([1., .84, .65][_quality])


func update_view(eye: Vector3, indoors: float) -> void:
	if strength <= 0. or eye.distance_squared_to(_eye) < .09:
		return
	_eye = eye
	# The teaching block and library have solid slabs every 4.55 m. Ease
	# across landings, and allow views through the windows from the street.
	var inside := indoors if Fixture._school_block(eye) else 0.
	var radius: float = [1., .84, .65][_quality]
	var budget: int = [40, 28, 16][_quality]
	_radii.clear()
	_near.clear()
	for fixture in _local:
		# Outside even the unscaled fade there is no light to update.
		# Include a guard band wider than the eye movement threshold.
		var distance := eye.distance_squared_to(fixture.position)
		var outer := (fixture.fade.x + fixture.fade.y) * radius + 1.
		if distance > outer * outer:
			continue
		_near.append(fixture)
		var weight := radius
		if inside > 0. and fixture.floor_center != INF:
			var height := absf(eye.y - fixture.floor_center)
			weight *= 1. - .94 * inside * smoothstep(2.3, 3.55, height)
		fixture.weight = weight
		var reach := (fixture.fade.x + fixture.fade.y) * weight
		if distance < reach * reach:
			_radii.append(sqrt(distance) / reach)
	# Keep the nearest pools relative to each light's reach. Use the first
	# excluded light as the zero-energy edge instead of toggling shadows.
	var limit := 1.
	if _radii.size() > budget:
		_radii.sort()
		limit = _radii[budget]
	# Contract immediately to stay inside the budget. Wait for room
	# before expanding again when two boundary fixtures trade places.
	if limit < _limit or limit >= _limit + .015 or limit == 1.:
		_limit = limit
	for fixture in _near:
		fixture.set_radius(fixture.weight * _limit)



static func configure_shadows(viewport: Viewport) -> void:
	# Many lanterns and pendants overlap a single view. Trade the eight
	# largest slots for 32 medium ones within the existing atlas budget.
	viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	viewport.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16


func register_light(light: Light3D) -> void:
	# The oblique sources behind the north glazing simulate *daylight*
	# on the desks. They aren't additional classroom lamps at night.
	var p := light.position
	var spot := light as SpotLight3D
	if spot and absf(p.z + 137.97) < .1 and spot.basis.z.z < -.8:
		_window_bounce[spot] = spot.light_energy
		return
	_pendants.append(light)
	light.shadow_caster_mask &= ~LAMP_TRANSPARENT
	light.shadow_blur = 1.5
	# Indoor fittings have a short fade. The default shadow distance
	# would still draw whole classrooms after their light has disappeared.
	light.distance_fade_shadow = light.distance_fade_begin
	# Three existing fittings under the viewing deck. Their short indoor
	# fade would switch them off when seen from the approach to the track.
	if spot and absf(p.x) < .1 and p.y < 3. and p.z < -199. and p.z > -214.:
		_tunnel[spot] = Vector2(spot.distance_fade_begin, spot.spot_range)


func register(part: MeshInstance3D, diffuser: int) -> void:
	# The packed furniture decals target layer 1. Preserve the contact
	# shadows of outdoor benches on grass moved to the lamp pass layer.
	if part.get_child_count() > 0:
		var contact := part.get_node_or_null("Footprint") as Decal
		if contact:
			contact.cull_mask |= LAMP_TRANSPARENT
	var key := part.mesh.resource_name
	if key in LANTERNS:
		part.layers = LAMP_TRANSPARENT
		_add(part, LANTERNS[key])
	elif key == "Bridgehead   /   lanterns":
		part.layers = LAMP_TRANSPARENT
		for x: float in [-1.74, 1.74]:
			for z: float in [-6.36, 6.36]:
				_add(part, Vector3(x, .942, z))
	elif key == ARCADE:
		_arcade(part, diffuser)
	elif key == "Reflecting pool • thirty-two coping stones and celadon lining":
		# One recessed light per figure. Short beams stay within the bowl.
		for i in 3:
			var offset := Vector3(1.5, .32, 3.54).rotated(Vector3.UP, i * TAU / 3.)
			var accent := _beam(part, offset, 32.)
			accent.basis = Basis.looking_at(Vector3.UP * 3.12 - offset)
			accent.light_color = Color("ffdfba")
			accent.light_specular = .32
			accent.spot_range = 6.5
			accent.spot_angle = 24.
			accent.spot_attenuation = 1.28
			_power[accent] = 1.28
	elif key == "Floodlights • 3 by 7 reflectors":
		_flood(part, Vector3(0, 19.4, -1.15), -31.0)
	elif key == "Grandstand • lighting banks":
		_grandstand(part)
	elif key == "Floodlight • four luminaires":
		_flood(part, Vector3(0, 11., .49), 21.0)
	elif part.mesh.get_surface_count() == 1 and part.layers == 1:
		# A shadow map per lamp should draw masonry, solid props and
		# runners, without redrawing every blade or animated water drop.
		var surface := part.mesh.surface_get_material(0) as ShaderMaterial
		if surface and (surface.shader in [FOLIAGE, WATER] or
				(surface.shader == BLADES and part.get_aabb().size.y < .5)):
			part.layers = LAMP_TRANSPARENT


func _grandstand(part: MeshInstance3D) -> void:
	# The original reflector faces point onto the track. Give each bank
	# a smaller set of rear louvres for the stairs, batched in one draw.
	var face := QuadMesh.new()
	face.size = Vector2(.42, .17)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color.BLACK
	glass.emission_enabled = true
	glass.emission = Color("daeaff")
	glass.emission_energy_multiplier = 2.
	face.material = glass
	var slots := MultiMesh.new()
	slots.transform_format = MultiMesh.TRANSFORM_3D
	slots.mesh = face
	slots.instance_count = 4 * 7
	var index := 0
	for x: float in [-43., -13., 17., 47.]:
		var center := Vector3(x, 14.7, -207.9 if x < 0 else -208.8)
		_flood(part, center + Vector3.FORWARD * 1.15, -31.0)
		_flood(part, center + Vector3.BACK * .35, 17., .16)
		for j in range(-3, 4):
			var p := center + Vector3(j * .63, -.14, .098)
			slots.set_instance_transform(index, Transform3D(Basis.IDENTITY, p))
			index += 1
	_louvres = MultiMeshInstance3D.new()
	_louvres.multimesh = slots
	_louvres.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_louvres.hide()
	part.add_child(_louvres)


func _arcade(part: MeshInstance3D, diffuser: int) -> void:
	# All the flush ceiling lights are in one mesh with the roof seams.
	# Cluster the milk-glass vertices into individual 45 cm fittings.
	var boxes: Array[AABB] = []
	for index in part.mesh.get_surface_count():
		var arrays := part.mesh.surface_get_arrays(index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			if roundi(uv[i].x) != diffuser:
				continue
			var p := vertices[i]
			var box := 0
			while box < boxes.size() and boxes[box].get_center().distance_squared_to(p) > 1.:
				box += 1
			if box == boxes.size():
				boxes.append(AABB(p, Vector3.ZERO))
			else:
				boxes[box] = boxes[box].expand(p)
	for box in boxes:
		_add(part, box.get_center() + Vector3.DOWN * .1, true)


func _beam(part: MeshInstance3D, offset: Vector3, fade: float) -> SpotLight3D:
	var beam := SpotLight3D.new()
	beam.position = offset
	beam.shadow_enabled = true
	beam.shadow_caster_mask &= ~LAMP_TRANSPARENT
	beam.shadow_normal_bias = .5
	beam.shadow_blur = 1.65
	# Keep the shadow until its light has faded too. A shadow-only fade
	# can briefly project a lantern through a wall as the camera moves.
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = fade
	beam.distance_fade_shadow = fade
	beam.distance_fade_length = fade * .6
	beam.hide()
	part.add_child(beam)
	return beam


func _flood(part: MeshInstance3D, offset: Vector3, reach: float, intensity := .43) -> void:
	var beam := _beam(part, offset, 96.)
	beam.basis = Basis.looking_at(Vector3(0, -offset.y, reach))
	beam.light_color = Color("e8f3ff")
	beam.light_specular = .16
	beam.spot_angle = 56.
	beam.spot_range = absf(reach) * 2.7
	beam.spot_attenuation = .74
	beam.spot_angle_attenuation = .78
	# Balance neighbouring banks at their aim points on the oval.
	_power[beam] = intensity * pow(Vector2(offset.y, reach).length(), beam.spot_attenuation)
	floodlights.append(beam)


func _add(part: MeshInstance3D, offset: Vector3, ceiling := false) -> void:
	var lamp := _beam(part, offset, 25.)
	lamp.basis = Basis.looking_at(Vector3.DOWN, Vector3.BACK)
	lamp.light_color = Color("ffe1bf" if ceiling else "ffd49b")
	lamp.light_specular = .17
	var height := clampf(lamp.global_position.y, 1., 7.)
	# Angular penumbra fades ahead of the range limit. Set illuminance
	# under the diffuser independently of the outer culling radius.
	lamp.spot_angle = 54. if ceiling else 70.
	lamp.spot_range = height * (2.2 if ceiling else 3.1)
	lamp.spot_attenuation = 1.22
	lamp.spot_angle_attenuation = .94
	var pool := .17 if ceiling else lerpf(.12, .34, smoothstep(1., 3.3, height))
	_power[lamp] = pool * pow(height, lamp.spot_attenuation)
	lamps.append(lamp)


func illuminate(amount: float, twilight: float) -> void:
	for fill in _window_bounce:
		fill.light_energy = _window_bounce[fill] * (1. - twilight)
	# A tiny positive value at sunrise must still reach exactly zero,
	# otherwise hidden lamps can keep allocating shadows through the day.
	if amount == strength:
		return
	var switching := (amount > 0.) != (strength > 0.)
	strength = amount
	if switching:
		# Reset the view-dependent radii for daytime pendant highlights.
		set_quality(_quality)
	if _louvres:
		_louvres.visible = strength > 0.
		_louvres.transparency = 1. - strength
	for beam in _power:
		beam.visible = strength > 0.
		beam.light_energy = strength * _power[beam]
	for spot in _tunnel:
		spot.distance_fade_begin = lerpf(_tunnel[spot].x, 44., strength)
		spot.distance_fade_shadow = spot.distance_fade_begin
		spot.spot_range = lerpf(_tunnel[spot].y, 5.2, strength)
	for light in _pendants:
		if switching:
			light.shadow_enabled = strength > 0.
		light.shadow_opacity = strength
