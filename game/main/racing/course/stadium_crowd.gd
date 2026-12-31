extends RefCounted

const Kit := preload("res://game/main/racing/course/academy_kit.gd")
const NAVY := Color("213953")
const TEAL := Color("078981")
const WHITE := Color("f7fcf5")
const SHIRTS := [NAVY, TEAL, Color("e27361"), Color("7b91bc"), WHITE, Color("ffbb48"),
		Color("bf94c9"), Color("dbe3ed")]

# One visibility parent per wing switches the entire crowd in a single step.
# Rails, signs and flagpoles remain in the separate course batches.
class Batch:
	var poses: Array[Transform3D] = []
	var colours := PackedColorArray()

	func add(base: Transform3D, point: Vector3, size: Vector3, tone: Color) -> void:
		poses.append(base * Transform3D(Basis.from_scale(size), point))
		colours.append(tone)

	func build(mesh: PrimitiveMesh, paint: Material, bounds: AABB) -> MultiMeshInstance3D:
		mesh.material = paint
		var group := MultiMesh.new()
		group.mesh = mesh
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_colors = true
		group.instance_count = poses.size()
		for i in poses.size():
			group.set_instance_transform(i, poses[i])
			group.set_instance_color(i, colours[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = group
		node.custom_aabb = bounds
		return node


var _bodies := Batch.new()
var _limbs := Batch.new()
var _distant := Batch.new()
var _random: RandomNumberGenerator
var _bounds: AABB


func build(parent: Node3D, kit: Kit, site: Transform3D, deck: Transform3D,
		wing: float, rng: RandomNumberGenerator) -> void:
	_random = rng
	_bounds = AABB(deck * Vector3(0, 4.56, -207.18), Vector3.ZERO)
	_seating(kit, deck)
	_terraces(site, wing)
	for i in 57:
		if i%12 != 0 and _random.randf() > 0.2:
			_spectator(deck.translated_local(Vector3((i-28)*0.66, 4.56, -207.18)), true)
	_bounds = _bounds.grow(2.0)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.82
	var far := _distant.build(_sphere(5, 2), paint, _bounds)
	far.name = "CrowdLeft" if wing < 0 else "CrowdRight"
	far.visibility_range_begin = 138.0
	far.visibility_range_begin_margin = 6.0
	far.visibility_range_end = 380.0
	far.visibility_range_end_margin = 8.0
	parent.add_child(far)
	var pipe := CylinderMesh.new()
	pipe.radial_segments = 8
	pipe.rings = 0
	pipe.height = 1
	pipe.top_radius = 1
	pipe.bottom_radius = 1
	for detail in [_bodies.build(_sphere(8, 4), paint, _bounds), _limbs.build(pipe, paint, _bounds)]:
		detail.visibility_parent = ^".."
		far.add_child(detail)


func _sphere(segments: int, rings: int) -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radial_segments = segments
	ball.rings = rings
	ball.radius = 1
	ball.height = 2
	return ball


func _limb(base: Transform3D, a: Vector3, b: Vector3, radius: float, tone: Color) -> void:
	var axis := b - a
	var joint := Transform3D(Basis(Quaternion(Vector3.UP, axis.normalized())), (a + b) * 0.5)
	_limbs.add(base * joint, Vector3.ZERO, Vector3(radius, axis.length(), radius), tone)


# Match the source's four banks, centre aisles and alternating shell colours.
func _seating(kit: Kit, deck: Transform3D) -> void:
	for colour in Kit.SEATS.size():
		var seats: Array[Transform3D] = []
		for row in 3:
			for bank in 4:
				if (row + bank) % Kit.SEATS.size() != colour:
					continue
				for column in 16:
					var x := (bank - 1.5)*9.532 + (column - 7.5)*0.532
					var chair := deck.translated_local(Vector3(x, 5.325-0.255*row, -197.317-0.96*row))
					seats.append(chair)
					if _random.randf() < 0.78:
						_spectator(chair, false)
		kit.cluster(Kit.SEATS[colour], seats, 172)


func _terraces(site: Transform3D, wing: float) -> void:
	# The open banks in tools/tracen/sports/athletics.py have 1 m deep steps,
	# 40 cm risers and a clear flight of stairs between each pair of banks.
	for bank: float in [16.2, 39.2, 62.2]:
		for row in [1, 3, 5, 7]:
			var x := _random.randf_range(-8.3, 5.0)
			var front := site.translated_local(Vector3(wing*bank + x, 0.4*row, -217.28 + row))
			for seat in _random.randi_range(2, 6):
				var place := front.translated_local(Vector3(0.65*seat, 0, 0))
				_spectator(place.rotated_local(Vector3.UP, _random.randf_range(-0.32, 0.32)), false, true)


func _spectator(base: Transform3D, standing: bool, nearby := false) -> void:
	var shirt: Color = SHIRTS[_random.randi_range(0, SHIRTS.size()-1)]
	var skin := Color("f3c498").lerp(Color("bf886d"), _random.randf()*0.65)
	var hair := Color("312b39").lerp(Color("995f49"),_random.randf())
	var y := (0.95 if standing else 0.51)+_random.randf_range(-0.05,0.06)
	_bounds = _bounds.expand(base.origin)
	# Keep the pose, shirt and hair colour across the change in detail.
	_distant.add(base, Vector3(0, y+0.23, 0), Vector3(0.26, 0.36, 0.185), shirt)
	_bodies.add(base, Vector3(0, y+0.24, 0), Vector3(0.201, 0.334, 0.14), shirt)
	for batch: Batch in [_bodies, _distant]:
		batch.add(base, Vector3(0, y+0.655, -0.03), Vector3(0.121, 0.155, 0.125), skin)
		batch.add(base, Vector3(0, y+0.726, 0.005), Vector3(0.135, 0.114, 0.144), hair)
	if nearby:
		var style := _random.randi_range(0, 3)
		if style == 0:
			_bodies.add(base, Vector3(0,y+0.772,-0.02), Vector3(0.146,0.102,0.155), TEAL)
			_bodies.add(base, Vector3(0,y+0.734,-0.162), Vector3(0.135,0.012,0.094), TEAL)
		elif style == 1:
			_bodies.add(base, Vector3(0,y+0.555,0.097), Vector3(0.142,0.227,0.094), hair)
		elif style == 2:
			_bodies.add(base, Vector3(0,y+0.725,0.143), Vector3(0.083,0.105,0.098), hair)
		_bodies.add(base, Vector3(0,y+0.449,0), Vector3(0.124,0.055,0.14), WHITE if shirt != WHITE else TEAL)
	for side: float in [-1,1]:
		var raised := (standing or nearby) and _random.randf() < 0.32
		var hand := Vector3(side*0.22, y+(0.81 if raised else 0.11), -0.25)
		var elbow := Vector3(side*0.23,y+(0.51 if raised else 0.15),-0.09)
		if raised:
			_distant.add(base, Vector3(side*0.21, y+0.58, -0.12), Vector3(0.069, 0.27, 0.09), skin)
		var leg := Vector3(side*0.11, y*0.5, -0.02 if standing else -0.22)
		_distant.add(base, leg, Vector3(0.098, y*0.56, 0.10 if standing else 0.235), NAVY)
		if nearby:
			_bodies.add(base, hand, Vector3(0.048,0.062,0.046), skin)
			_bodies.add(base, Vector3(side*0.12,0.041,-0.463), Vector3(0.079,0.06,0.136), Color("394051"))
			_bodies.add(base, Vector3(side*0.045,y+0.651,-0.146), Vector3(0.013,0.02,0.012), hair)
		_limb(base,Vector3(side*0.13,y+0.4,0),elbow,0.067,shirt)
		_limb(base,elbow,hand,0.043,skin)
		if standing:
			_limb(base,Vector3(side*0.105,y,0),Vector3(side*0.12,0.02,-0.04),0.086,NAVY)
		else:
			_limb(base,Vector3(side*0.11,y,0),Vector3(side*0.12,y-0.08,-0.37),0.078,NAVY)
			_limb(base,Vector3(side*0.12,y-0.08,-0.37),Vector3(side*0.12,0.02,-0.4),0.066,NAVY)
