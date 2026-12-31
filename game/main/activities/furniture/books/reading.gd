extends RefCounted

const BookVolume := preload("res://game/main/activities/furniture/books/book_volume.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const CONTACT := .39
const CLEAR := .61
const OPEN := .77

var book: Node3D
var page: Node3D
var source: BookVolume
var held: MeshInstance3D
var _top: MeshInstance3D
var _leaves: Array[Node3D] = []
var _facing: Node3D
var _half: float
var _depth: float
var _origin: Transform3D
var _grasp: Vector3
var _turn := 0.0
var _opening := 0.0
var _progress := 0.0
var _seconds := 0.0
var _flick := 0.0
var _closing := 0.0
var _carry: Vector3
var _withdraw := 0.0
var _left: Vector3
var _right: Vector3


func bind(parent: Node3D) -> void:
	_facing = parent
	book = Node3D.new()
	book.name = "Reading"
	parent.add_child(book)
	# The map supplies the cover. Only the page interiors, normally invisible
	# in a closed book, and the single turning sheet are added here.
	for side: float in [1.0, -1.0]:
		var leaf := Node3D.new()
		book.add_child(leaf)
		_leaves.append(leaf)
		_paper(leaf, Vector3(.5, 0, 0), Vector3(.97, .001, .964), "fff3d6")
		_paper(leaf, Vector3(.5, side * .0008, .339), Vector3(.55, .001, .051), "a85440")
		for row in 11:
			var line := .50 if row % 4 == 3 else .72
			_paper(leaf, Vector3(.50, side * .0008, .226 - row * .062), Vector3(line, .001, .012), "726a62")
	page = Node3D.new()
	book.add_child(page)
	_paper(page, Vector3(-.50, 0, 0), Vector3(.957, .001, .96), "ffefd4")
	book.hide()


func _paper(parent: Node3D, at: Vector3, extent: Vector3, tint: String) -> void:
	var part := MeshInstance3D.new()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(tint)
	var block := BoxMesh.new()
	block.size = extent
	block.material = paint
	part.mesh = block
	part.position = at
	parent.add_child(part)


func begin(volume: BookVolume) -> void:
	source = volume
	_origin = volume.transform.orthonormalized()
	_half = volume.size.x * volume.transform.basis.x.length() * (.5 if volume.open else 1.0)
	_depth = volume.size.z * volume.transform.basis.z.length()
	_grasp = _origin.origin
	if volume.upright:
		_grasp -= _origin.basis.x * _half * .48
	_grasp = _origin.affine_inverse() * _grasp


func restore() -> void:
	if source:
		source.restore()
	held = null
	if is_instance_valid(_top):
		_top.hide()
		_top.queue_free()
	_top = null
	book.hide()
	page.hide()
	source = null


func _take() -> bool:
	book.global_transform = _origin
	held = source.take(book)
	if not held:
		return false
	book.show()
	if not source.open:
		_top = MeshInstance3D.new()
		_top.mesh = held.mesh
		book.add_child(_top)
		_top.hide()
	return true


# Detach at first contact, clear the shelf horizontally, then rotate the
# actual volume into the reader's hands. The reverse path docks it in place.
func move(progress: float, elapsed: float, size: float, returning := false) -> bool:
	_progress = progress
	_seconds = elapsed
	if progress >= CONTACT and not held and not _take():
		return false
	if progress < CONTACT and held:
		var volume := source
		restore()
		source = volume
	var clear := smoothstep(CONTACT, CLEAR, progress)
	var rotate := smoothstep(CLEAR, OPEN, progress)
	# Shut the two halves before rotating the spine back to the shelf.
	# A page already on the other side must not flip backwards on E.
	# Give the wrist more time as it crosses the spine at 90 degrees.
	var u := smoothstep(OPEN, 1.0, progress)
	_opening = u + .54 * u * (1 - u) * (1 - 2 * u)
	_closing = sin(PI * _opening) if returning and not source.open else 0.0
	var phase := fposmod(elapsed, 4.6)
	_turn = smoothstep(3.34, 4.16, phase)
	if returning:
		_turn = lerpf(roundf(_turn), _turn, smoothstep(.90, 1, progress))
	_flick = sin(TAU * smoothstep(.0, .62, _turn))
	var from := _facing.global_transform.affine_inverse() * _origin
	var start := from.origin
	_carry = Vector3(.012 * sin(elapsed * 1.42), 1.101 + .009 * sin(2.15 * elapsed), .298) * size
	_carry.y -= .016 * _closing * size
	var draw := -from.basis.x * (_half + .036) if source.upright else Vector3.UP * .146
	if not source.upright:
		# Draw toward the body as soon as the cover clears the stack.
		draw -= start.slide(Vector3.UP).normalized() * maxf(0.0, start.slide(Vector3.UP).length() - .413) * smoothstep(.0, .8, clear)
	var extracted := start + draw + from.basis * _grasp
	_withdraw = clampf(.323 - extracted.slide(Vector3.UP).length() / size, 0.0, .095) if source.upright else 0.0
	var to := Basis(Vector3.RIGHT, -.67)
	book.basis = from.basis.slerp(to, rotate).orthonormalized()
	book.position = (start + draw * clear).lerp(_carry, rotate)
	# Pulling a deep volume leaves the hands near the body. Raise it once
	# the fore edge clears its neighbours. Open toward the reader's right.
	book.position.y += .033 * sin(PI * rotate)
	# Clear room between the wrist and the chest for the rolling cover.
	var arc := sin(PI * _opening)
	book.position += Vector3(0, -.009, .088) * arc * size
	# Let the cover leave the chest before both hands turn it over.
	var crossing := 0.0 if source.open else rotate * (1.0 - _opening)
	book.position += Vector3(-.092, -.027, .05) * crossing * size
	var grasp_point := book.transform * _grasp
	if not source.upright:
		var near := -start.slide(Vector3.UP).normalized()
		grasp_point += near * minf(_depth * .32, .09) * (1.0 - rotate)
	_right = grasp_point
	_left = Vector3(.203, 1.017, .183) * size
	if not held:
		return true
	var half_angle := .122 * _opening
	var hinge := Vector3.LEFT * .5 * _half * (1.0 - _opening)
	var hand_point := Vector3(_half * .89, 0, -.16 * _depth)
	var bottom := Basis(Vector3.BACK, half_angle)
	var top := Basis(Vector3.BACK, PI * _opening - half_angle)
	var thickness := source.size.y * source.transform.basis.y.length()
	if not source.open and _opening > 0.0:
		# Divide the original thickness about its spine. Both halves retain
		# the binding, dimensions, UVs and finish of this particular copy.
		var scale_half := source.transform.basis.get_scale() * Vector3(1, .5, 1)
		held.transform = Transform3D(bottom.scaled_local(scale_half), hinge + bottom * Vector3(_half * .5, -.25 * thickness, 0))
		_top.transform = Transform3D(top.scaled_local(scale_half), hinge + top * Vector3(_half * .5, .25 * thickness, 0))
		_top.show()
	else:
		held.transform = Transform3D(Basis.from_scale(source.transform.basis.get_scale()), Vector3.ZERO)
		if _top:
			_top.hide()
	for i in 2:
		var leaf := _leaves[i]
		leaf.visible = not source.open and _opening > .015
		var basis := bottom if i == 0 else top
		var side := 1.0 if i == 0 else -1.0
		leaf.transform = Transform3D(basis.scaled_local(Vector3(_half, 1, _depth)), hinge + basis.y * side * .001)
	if source.open:
		hinge = Vector3.ZERO
		bottom = Basis.IDENTITY
		top = Basis(Vector3.BACK, PI)
	var support := book.transform * (hinge + bottom * hand_point)
	var lift := book.transform * (hinge + top * hand_point)
	_left = _left.lerp(support, smoothstep(.48, .765, progress))
	_right = _right.lerp(lift, smoothstep(.63, .785, progress))
	page.visible = _turn > 0 and _turn < 1
	page.position = Vector3.UP * (thickness * .50 + .004 if source.open else .003)
	page.rotation.z = lerpf(-.14, -PI + .14, _turn)
	page.scale = Vector3(_half, 1, _depth)
	var flip := sin(PI * _turn)
	_right += Vector3(_half * 1.21, .062, .068) * flip
	_right += Vector3(.006, .015, -.004) * _flick * size
	return true


func posture(pose: Pose) -> void:
	# Keep leaning until the book actually comes within forearm reach.
	var press := 1.0 - smoothstep(CLEAR, OPEN, _progress)
	pose.motion = Pose.Motion.READ
	pose.progress = _progress
	pose.effort = press
	pose.impact = sin(PI * _turn)
	var height := _right.y / pose.size
	var low := clampf(1.18 - height, 0.0, .55)
	var far := clampf(_right.slide(Vector3.UP).length() / pose.size - .35, 0.0, .43)
	var lean := clampf(.095 + low * .86 + far * 1.30, .04, .82)
	var twist := far * .95
	var rise := smoothstep(1.33, 1.72, height)
	var dip := smoothstep(1.035, 1.15, pose.size) * smoothstep(.36, .54, _progress)
	dip *= 1.0 - smoothstep(.66, .84, _progress)
	pose.shift = Vector3(_right.x * .23, -.43 * low + .067 * rise, far * .545) * press * pose.size
	pose.shift.y -= .072 * dip * pose.size
	# Give the gripping hand room to draw a deep book away from its
	# neighbours while the feet stay planted at the shelf.
	var withdraw := smoothstep(CONTACT, CLEAR, _progress) * press
	pose.shift.z -= _withdraw * withdraw * pose.size
	var sway := sin(_seconds * 1.42) * _opening
	pose.shift += Vector3(.016 * sway, -.003 * _opening, 0) * pose.size
	var pitch := lerpf(.045, lean * (1.0 - .68 * rise), press) + .069 * sin(PI * _opening)
	pose.turns.Hip = Quaternion.from_euler(Vector3(.09 * pitch, twist * .14 * press, -.019 * sway))
	pose.turns.Waist = Quaternion.from_euler(Vector3(.69 * pitch, twist * .57 * press, 0))
	pose.turns.Spine = Quaternion.from_euler(Vector3(.22 * pitch, twist * .29 * press, -.023 * pose.impact))
	pose.turns.Head = Quaternion.from_euler(Vector3(.048 + .012 * sin(1.5 * pose.clock),
			.056 * sin(2.34 * pose.clock) + .086 * pose.impact, .024 * pose.impact))
	pose.turns.Neck = Quaternion.from_euler(Vector3(.39 - press * (lean * .64 + .15), .083 * sin(_turn * PI) - twist * press, 0))


func study(pose: Pose) -> void:
	posture(pose)
	hands(pose)


func hands(pose: Pose) -> void:
	var beat := fposmod(_seconds, 4.6)
	# Track the lines, reset more quickly at the margin and lead the
	# moving page with the eyes. Keep the binding fixed under both hands.
	var line := fposmod(beat / .86, 1.0)
	var scan := .5 - smoothstep(0.0, .79, line) + smoothstep(.79, 1.0, line)
	var page_side := 1.0 - 2 * smoothstep(1.56, 1.88, beat) + 2 * smoothstep(3.53, 4.13, beat)
	var yaw := (.081 * page_side + .066 * scan) * _opening
	pose.turns.Neck *= Quaternion.from_euler(Vector3(.024 * _closing, yaw * .42, 0))
	pose.turns.Head *= Quaternion.from_euler(Vector3(.022 * _opening * sin(1.9 * beat), yaw * .58, .016 * page_side * _opening))
	var ahead := fposmod((beat + .116) / .86, 1.0)
	var eyes := .5 - smoothstep(0, .79, ahead) + smoothstep(.79, 1.0, ahead)
	var line_drop := .15 * fposmod(beat / 1.81, 1.0)
	pose.attend((.47 * page_side + 1.02 * eyes) * _opening, -.55 - line_drop, pose.mix)
	pose.sculpt(&"read", _progress)
	pose.sculpt(&"close", _opening, _closing)
	pose.sculpt(&"page", _turn, pose.impact)
	for side in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		pose.leg(side, pose.rest["Ankle_" + side], Quaternion.IDENTITY)
		var hand := _left if s > 0 else _right
		var angle := clampf((1.13 - hand.y / pose.size) * 1.9, -.83, .52)
		var pitch := lerpf(angle, -.32, smoothstep(CLEAR, 1.0, _progress))
		if side == "R":
			pitch += .16 * sin(PI * _opening) - .22 * pose.impact + .15 * _flick
		else:
			pitch += .24 * sin(PI * _opening)
		var support := smoothstep(.52, .77, _progress)
		var pole := Vector3(1.07, -.58, -.18).lerp(Vector3(.79, -1.25, -.52), smoothstep(.64, .843, _progress))
		if side == "L":
			pole = Vector3(.96, -.36, -.54).lerp(Vector3(.88, -.36, -.27), support)
		pole = pole.lerp(Vector3(.95, -.21, -.34), smoothstep(.879, 1.0, _progress))
		# Steer the outside edge of a long right cuff past the skirt.
		if side == "R":
			pole += Vector3(.32, .13, 0) * smoothstep(.32, .365, pose.sleeve_room) * (1.0 - _opening)
			# The longest four-link jackets hang in the inside elbow path.
			if pose.rest.has(&"Sp_Si_Jacket0_FRR_03"):
				var swing := smoothstep(CLEAR, OPEN, _progress) * (1.0 - _opening)
				pole += Vector3(1.9, .39, 0) * swing
		# Estimate the lower arm before solving around the grip. Let the
		# palm track the elbow through withdrawal and the page turn.
		pose.grasp(side, s, hand, pitch, pole, 0.0, .63)
		var free := sin(PI * pose.mix)
		var arm: String = "Arm_" + side
		pose.turns[arm] = Quaternion(Vector3.BACK, s * free * .62) * pose.turns[arm]
		# Lead with the index pad, letting the outer digits follow a
		# little later while the opposite hand supports the binding.
		var turn := pose.impact if side == "R" else .0
		pose.fingers(side, s, .58 - .24 * turn)
		pose.turns["Index_02_" + side] *= Quaternion(Vector3.BACK, s * (.077 + .12 * turn))
		pose.turns["Pinky_02_" + side] *= Quaternion(Vector3.BACK, -s * (.083 + .068 * turn))
		if side == "R":
			pose.turns.Thumb_01_R *= Quaternion(Vector3.UP, .31 * _flick - .11 * pose.impact)
			pose.turns.Thumb_02_R *= Quaternion(Vector3.BACK, .24 * pose.impact + .095 * _flick)


func grip(left: bool) -> Vector3:
	return _left if left else _right
