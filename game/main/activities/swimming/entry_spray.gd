## Reuse the entry spray for smaller hand and foot contacts during a length.
## All positions stay in the basin's frame after the swimmer moves on.
extends MultiMeshInstance3D

const DROPS := 38
const ARC := 24
const COUNT := DROPS + ARC
const LIFETIME := .74
const TIPS := [&"Middle_03_L", &"Middle_03_R", &"Toe_L", &"Toe_R"]
const SKIM_COUNT := 24
const SKIM_TIME := .36

var _age := PackedFloat32Array()
var _centres := PackedVector3Array()
var _last := PackedVector3Array()
var _skim := PackedVector4Array()


func _init() -> void:
	var water := StandardMaterial3D.new()
	water.vertex_color_use_as_albedo = true
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = .21
	var drop := SphereMesh.new()
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = water
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = drop
	multimesh.instance_count = 2 * COUNT
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reset()


func reset() -> void:
	hide()
	multimesh.visible_instance_count = 0
	_age.clear()
	_centres.clear()
	_last.clear()
	_skim.clear()


func advance(delta: float, rig: Skeleton3D, heading: Vector3, dive: bool) -> void:
	if _age.size() < 2:
		var root := global_transform.affine_inverse() * rig.global_transform
		var point := root * rig.get_bone_global_pose(rig.find_bone("Hip")).origin
		if _age.is_empty():
			var pair := "Hand_Attach_" if dive else "Toe_"
			var left := root * rig.get_bone_global_pose(rig.find_bone(pair + "L")).origin
			var right := root * rig.get_bone_global_pose(rig.find_bone(pair + "R")).origin
			point = left if left.y < right.y else right
		if point.y <= .0:
			_centres.append(point.slide(Vector3.UP))
			_age.append(0)
			multimesh.visible_instance_count = COUNT * _age.size()
			show()
	elif _age[1] >= LIFETIME:
		return
	for burst in _age.size():
		if _age[burst] < LIFETIME:
			_age[burst] += delta
			var strength := (.88 if dive else 1.12) * (1.0 if burst == 0 else .94)
			_draw_burst(burst, _age[burst], _centres[burst], heading, strength)
	if _age.size() == 2 and _age[1] >= LIFETIME:
		hide()


# Sample only the applied pose. Interpolate each downward crossing so the
# ripple stays where the fingertip entered, even on the fastest stroke.
func stroke(delta: float, rig: Skeleton3D, crawling: bool) -> void:
	if not _age.is_empty() and _age[-1] < LIFETIME:
		return
	if crawling:
		var frame := global_transform.affine_inverse() * rig.global_transform
		if _last.is_empty():
			_last.resize(TIPS.size())
			_last.fill(Vector3.ZERO)
		for i in TIPS.size():
			var bone := rig.find_bone(TIPS[i])
			if bone < 0:
				continue
			var point := frame * rig.get_bone_global_pose(bone).origin
			var prior := _last[i]
			if prior.y > 0 and point.y <= 0 and _skim.size() < TIPS.size():
				var at := prior.lerp(point, prior.y / (prior.y - point.y))
				var strength := clampf((prior.y - point.y) / maxf(delta, .00001) * .27, .33, .56)
				_skim.append(Vector4(at.x, strength, at.z, 0))
			_last[i] = point
	else:
		_last.clear()
	if _skim.is_empty():
		return
	for i in range(_skim.size() - 1, -1, -1):
		var hit := _skim[i]
		hit.w += delta
		if hit.w >= SKIM_TIME:
			_skim.remove_at(i)
		else:
			_skim[i] = hit
	for i in _skim.size():
		var hit := _skim[i]
		_draw_burst(i, hit.w, Vector3(hit.x, 0, hit.z), Vector3.ZERO, hit.y, true)
	multimesh.visible_instance_count = SKIM_COUNT * _skim.size()
	visible = not _skim.is_empty()


func _draw_burst(burst: int, t: float, origin: Vector3, heading: Vector3, strength: float, skim := false) -> void:
	var fade := 1.0 - smoothstep(.09, SKIM_TIME if skim else LIFETIME, t)
	var count := SKIM_COUNT if skim else COUNT
	var seed := origin.x + origin.z if skim else float(burst)
	for i in count:
		var angle := 2.39996 * i + seed
		var spoke := Vector3(cos(angle), 0, sin(angle))
		var stagger := fposmod(i * .618034 + seed * .31, 1.0)
		var piece := Transform3D.IDENTITY
		var alpha := fade
		if i < (12 if skim else DROPS):
			var u := t - .056 * stagger
			var velocity := spoke * (.50 + .81 * stagger) + heading * .75
			if skim:
				velocity *= .56
			velocity.y = (1.28 + 1.49 * fposmod(.427 * i, 1.0)) * strength
			piece.origin = origin + velocity * u - Vector3.UP * (4.905 * u * u)
			velocity.y -= 9.81 * u
			if u < 0 or piece.origin.y < 0:
				alpha = 0
			var size := (.014 + .025 * stagger) * strength
			piece.basis = Basis.looking_at(velocity, Vector3.UP).scaled_local(Vector3(size, size, size * 1.96))
		else:
			var r := (.085 + .72 * t + .055 * stagger) * (.63 if skim else 1.0)
			piece.origin = origin + spoke * r + heading * (.24 * t) + Vector3.UP * .009
			piece.basis = Basis.looking_at(spoke, Vector3.UP).scaled_local(Vector3(r * .32, .012, .024 if skim else .041))
			alpha *= .76
		var index := i + burst * count
		multimesh.set_instance_transform(index, piece)
		multimesh.set_instance_color(index, Color(.73, .94, 1.0, alpha))
