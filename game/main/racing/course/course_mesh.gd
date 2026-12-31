extends Node3D

const CourseSummary := preload("res://game/main/apis/catalog/models/CourseSummary.gd")
const RaceConstants := preload("res://game/main/apis/race/RaceConstants.gd")
const CourseLine := preload("res://game/main/racing/course/course_line.gd")
const Kit := preload("res://game/main/racing/course/academy_kit.gd")
const Parts := preload("res://game/main/racing/course/stadium_parts.gd")
const FinishLine := preload("res://game/main/racing/course/finish_line.gd")
enum Ground { BERMUDA, RYE, DIRT, LAWN, SAND, CINDER, PATH, CHALK }
const FINISHES := ["Bermuda grass", "Irish rye", "Harrowed earth", "Clover", "River sand",
		"Inner cinder", "Concourse", "Chalk white enamel"]
const FALLBACK := ["74a344", "68983d", "c77b50", "578743", "dab78a", "c18056", "b2ad9f", "f7fcf5"]
const RUN_IN := 55.0
const RUN_OUT := 80.0
const APRON := 46.0
const SKIRT := 14.0
const PRACTICE_RAIL := 22.5

var _rows := PackedInt32Array()
var _boards: Array[Label3D] = []
var _tenths := -1
var finish_line := FinishLine.new()
var _surface := SurfaceTool.new()
var kit: Kit
var _parts: Parts
var _half := 6.0
var _inside := 1.0
var _distance := 0.0
var _floor_y := 0.0


func update_clock(tick: int, eye: Vector3) -> void:
	var tenths := floori(tick * 10.0 / RaceConstants.TICK_RATE)
	if tenths == _tenths:
		return
	_tenths = tenths
	var stamp := ""
	for board in _boards:
		# Beyond reading distance only refresh whole seconds. Changing
		# Label3D.text reshapes the label and rebuilds the glyph mesh.
		if tenths % 10 != 0 and board.position.distance_squared_to(eye) > 220.0 * 220.0:
			continue
		if stamp.is_empty():
			stamp = "%d:%02d.%d" % [floori(tenths/600.0), floori(tenths/10.0)%60, tenths%10]
		board.text = stamp


func build(line: CourseLine, course: CourseSummary) -> void:
	if not kit:
		kit = Kit.new()
	kit.parent = self
	_parts = Parts.new(self, course.courseId, kit)
	_half = line.width * 0.5
	_inside = -line.outside
	for label: String in FINISHES:
		_rows.append(kit.finish_row(label))
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var end := line.mesh_end()
	var bounds := AABB(line.centres[0], Vector3.ZERO)
	for i in line.centres.size():
		if line.stations[i] > end:
			break
		bounds = bounds.expand(line.centres[i])
	_floor_y = bounds.position.y - 0.18
	var first := line.sample(0, _half)
	var previous := first
	if line.period == 0:
		_distance = -RUN_IN
		_section(first.translated_local(Vector3.BACK * RUN_IN), first, line.turf[0] != 0)
	for i in range(1, line.stations.size()):
		var m := line.stations[i]
		if m > end:
			break
		var next := line.sample(m, _half)
		_section(previous, next, line.turf[i-1] != 0)
		previous = next
	if line.period == 0:
		_section(previous, previous.translated_local(Vector3.FORWARD * RUN_OUT), line.turf[-1] != 0)
	var centre := bounds.get_center()
	centre.y = _floor_y
	var radius := bounds.size.length() * 0.5 + 1100.0
	_strip(Transform3D(Basis.IDENTITY, centre + Vector3.BACK * radius),
			Transform3D(Basis.IDENTITY, centre + Vector3.FORWARD * radius), -radius, radius, Ground.LAWN)
	_surface.set_material(kit.ground_material(_half))
	var path := MeshInstance3D.new()
	path.name = "Track"
	path.mesh = _surface.commit()
	_surface.clear()
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(path)
	_backdrop(line, course.venue, centre, bounds.size.length()*0.5)
	_verges(line)
	_decorate(line, course)
	_parts.build()
	_parts = null # Release the staging arrays once the batches own their transforms.


func _backdrop(line: CourseLine, venue: String, centre: Vector3, radius: float) -> void:
	# These three relief meshes share the academy's centre at Z = -131.5 m.
	var size_factor := maxf(0.83,(radius+280.0)/750.0)
	var green := venue in ["Sapporo","Hakodate","Fukushima","Morioka","Longchamp"]
	var angle := (venue.hash()%360)*PI/180
	var hills := Transform3D(Basis(Vector3.UP,angle).scaled_local(
			Vector3(size_factor, size_factor*(1.34 if green else 0.94), size_factor)),centre)
	for layer in range(1,4):
		kit.place(Kit.HILL+str(layer),hills.translated_local(Vector3(0,0,131.5)),0)
	for i in range(0,int(line.mesh_end()),80):
		var street := line.sample(i,_half).translated_local(Vector3(96*line.outside,0,0))
		street.origin.y = centre.y
		street = street.rotated_local(Vector3.UP,PI*0.5*line.outside)
		var block_index := floori(i / 80.0)
		var wooded := (block_index + venue.hash()) % 4 < (3 if green else 1)
		var blocks := Kit.GROVES if wooded else Kit.HOMES
		kit.place(blocks[block_index % blocks.size()], street, 550)
		if i%240 == 0:
			kit.place(Kit.HOTEL,street.translated_local(Vector3(25,0,52)),660)
	if line.period == 0:
		# Frame the launch and runoff beyond the straight extensions, too.
		for side: float in [-1,1]:
			var base := line.sample(0.0 if side > 0 else line.length, _half)
			base.origin.y = centre.y
			for j in range(-2,3):
				var block := base.translated_local(Vector3(j*78,0,side*146))
				var blocks := Kit.HOMES if j%2 else Kit.GROVES
				kit.place(blocks[posmod(j, blocks.size())], block, 530)
			for j in range(-10, 11):
				var tree := base.translated_local(Vector3(0, 0, side*(102.0 + 4.5*cos(j*1.27))))
				_parts.tree(tree, j*8.5)


func _verges(line: CourseLine) -> void:
	# Keep the fittings and grass in short, independently culled batches.
	# A closed course has one post at the seam. Straight courses continue
	# past the gate and finish so the beam always has supports.
	var first := -RUN_IN if line.period == 0 else 0.0
	var end := line.mesh_end() + (RUN_OUT if line.period == 0 else 0.0)
	var count := ceili((end - first) / 4.0)
	var spacing := (end - first) / count
	for i in range(0, count, 8):
		var grass: Array[Transform3D] = []
		var posts: Array[Transform3D] = []
		for j in range(i, mini(i + 8, count)):
			var m := first + j * spacing
			var post := _extended(line, m)
			var tuft := _extended(line, m + spacing * 0.5)
			for side: float in [-1, 1]:
				_rail_post(post, side * _half, side == _inside, posts)
				var verge := tuft.translated_local(Vector3(side * (_half + 0.41), -0.052, 0))
				grass.append(verge.rotated_local(Vector3.UP, side * PI * 0.5))
			_rail_post(post, _inside * PRACTICE_RAIL, false, posts)
			if line.period == 0 and j == count - 1:
				for x: float in [-_half, _half, _inside * PRACTICE_RAIL]:
					_rail_post(_extended(line, end), x, x == _inside * _half, posts)
		kit.cluster(Kit.SOCKET, posts, 116)
		kit.cluster(Kit.VERGE, grass, 42)


func _rail_post(base: Transform3D, x: float, brace: bool, posts: Array[Transform3D]) -> void:
	var pose := base.translated_local(Vector3(x, -0.052, 0))
	posts.append(pose.rotated_local(Vector3.UP, signf(x)*PI*0.5))
	var enamel := Color("285945") if brace else Parts.WHITE
	_parts.tube(pose, Vector3.UP*0.06, Vector3.UP*1.11, 0.037, enamel)
	if brace:
		_parts.tube(pose, Vector3(_inside*0.49, 0.03, 0), Vector3(0, 1.02, 0), 0.036, enamel)


func _extended(line: CourseLine, m: float) -> Transform3D:
	var clamped := clampf(m, 0.0, line.mesh_end())
	return line.sample(clamped, _half).translated_local(Vector3.FORWARD * (m - clamped))


func _section(a: Transform3D, b: Transform3D, turf: bool) -> void:
	var span := a.origin.distance_to(b.origin)
	if turf:
		# The school oval alternates two actual grasses in 1.5 m passes.
		var count := maxi(1, roundi(_half * 2.0 / 1.5))
		var cut := 2.0 * _half / count
		for i in count:
			_strip(a, b, cut*i - _half, cut*(i+1) - _half, Ground.RYE if i%2 else Ground.BERMUDA, span)
	else:
		_strip(a, b, -_half, _half, Ground.DIRT, span)
	_distance += span
	for side: float in [-1, 1]:
		var edge := _half * side
		_strip(a, b, edge, side*11, Ground.LAWN)
		_strip(a, b, side*11, side*13.8, Ground.PATH)
		if side == _inside:
			_strip(a, b, side*13.8, side*15, Ground.LAWN)
			_strip(a, b, side*15, side*22, Ground.CINDER if turf else Ground.SAND)
			_strip(a, b, side*22, side*APRON, Ground.LAWN)
			var beam := Vector3(side*PRACTICE_RAIL, 1.107, 0)
			_parts.rail(a * beam, b * beam)
		else:
			_strip(a, b, side*13.8, side*APRON, Ground.LAWN)
		# Join the elevated ribbon to the infield without a hard vertical cut.
		_strip(a, b, side*APRON, side*(APRON + SKIRT), Ground.LAWN, 0, true)
		_strip(a, b, edge-side*0.21, edge-side*0.14, Ground.CHALK)
		_parts.rail(a * Vector3(edge, 1.107, 0), b * Vector3(edge, 1.107, 0))


func _strip(a: Transform3D, b: Transform3D, left: float, right: float, finish: Ground,
		span := 0.0, slope := false) -> void:
	var y := 0.008 if finish == Ground.CHALK else 0.0
	var v0 := a * Vector3(left, y, 0)
	var v1 := a * Vector3(right, y, 0)
	var v2 := b * Vector3(left, y, 0)
	var v3 := b * Vector3(right, y, 0)
	if slope:
		v1.y = _floor_y
		v3.y = _floor_y
	if _rows[finish] < 0:
		_surface.set_color(Color(FALLBACK[finish]))
	_surface.set_uv(Vector2(_rows[finish], 1.0 if span > 0 else 0.0))
	var normal := (v1 - v0).cross(v2 - v0).normalized()
	_surface.set_normal(normal if normal.y > 0 else -normal)
	var corners := [v0, v1, v2, v3]
	for corner: int in [0, 2, 1, 1, 2, 3]:
		_surface.set_uv2(Vector2(left if corner%2 == 0 else right, _distance if corner < 2 else _distance + span))
		_surface.add_vertex(corners[corner])


func _decorate(line: CourseLine, course: CourseSummary) -> void:
	var end := int(line.mesh_end())
	var outside := line.outside
	var finish := line.sample(line.length, _half)
	finish_line.build(_parts, finish, line.width, course.venue)
	finish_line.update(line.length,line.period)
	var start := line.sample(0.0, _half)
	_parts.block(start, Vector3(0, 0.009, 0), Vector3(line.width, 0.018, 0.19), Parts.WHITE)
	_home_straight(line, course.venue)
	_training_loops(line)
	for i in range(0, end, 8):
		var base := line.sample(i, _half)
		var remaining := fposmod(line.length - i, end)
		var home := remaining > 5.0 and remaining < 195.0
		var offset := 30.0 + 6.0 * sin(i * 0.19)
		if not home:
			if i%16 == 0:
				_parts.tree(base, outside * (40.0 + 3.6*cos(i*0.09)))
			_parts.tree(base, outside * offset)
			if i%24 == 0:
				_parts.planting(base, outside*9.3)
			if i%120 == 0:
				_parts.lamp(base, outside*14.5)
		if i%240 == 80 and not home:
			kit.place(Kit.GAZEBO, base.translated_local(Vector3(_inside*29, 0, 0)), 200)
		elif i%32 == 0 and not home:
			_parts.tree(base, _inside*(offset+8.0))
		# Leave long views across the infield. Group planting at training
		# stations and keep shelters out of the sightline to the finish clock.
		var near_marker := absf(fposmod(remaining + 50.0, 100.0) - 50.0) < 8.0
		var near_board := absf(remaining - 42.0) < 9.0 or absf(remaining - (floorf(end*0.5) + 42.0)) < 9.0
		if not home and i%200 == 32 and remaining > 12 and not near_marker and not near_board:
			_parts.shelter(base, _inside)
		elif i%64 in [16, 24] and remaining > 12 and not near_marker:
			_parts.planting(base, _inside*9.2)
		if i%32 == 0 and remaining > 6:
			var tone := Parts.GOLD if i%64 == 0 else Parts.TEAL
			var foot := Vector3(outside*10.1, 0, 0)
			_parts.tube(base, foot-Vector3.UP*0.08, foot+Vector3.UP*1.28, 0.056, Parts.STEEL)
			_parts.flag(base, foot+Vector3.UP*3.86, tone)
			kit.place(Kit.LAMP, base.translated_local(Vector3(_inside*14.3, 0, 0)), 130)
		if i%160 in [16, 24, 32, 40]:
			var drill := base.translated_local(Vector3(_inside*27.0, 0, 0))
			kit.place(Kit.HURDLE, drill, 145)
			kit.place(Kit.CONE, drill.translated_local(Vector3(outside*1.65, 0, 0)), 90)
	for distance: float in [42.0, floorf(end*0.5)+42.0]:
		var at := line.sample(line.length-distance, _half)
		_boards.append(_parts.timing_board(at, _inside, course.venue))
	for m: float in [line.length-19.0, line.length-end*0.52]:
		kit.place(Kit.TOWER, line.sample(m, _half).translated_local(Vector3(_inside*32, 0, 0)), 400)
	for m: float in [line.length-end*0.32, line.length-end*0.59]:
		var at := line.sample(m, _half).translated_local(Vector3(outside*17.2, 0, 0))
		kit.place(Kit.STAND, at.rotated_local(Vector3.UP, -outside*PI*0.5))
	for i in range(100, mini(end, int(line.length)), 100):
		var m := line.length - i
		var base := line.sample(m, _half)
		var x := -outside * (_half+0.92)
		_parts.block(base, Vector3(x, 1.25, 0), Vector3(0.12,2.5,0.12), Parts.WHITE)
		for band in 4:
			_parts.block(base, Vector3(x, 0.38+band*0.43, 0), Vector3(0.15, 0.21, 0.15), Color("e45343"))
		_parts.block(base, Vector3(x, 2.4, 0), Vector3(1.65,0.86,0.15), Parts.NAVY)
		_parts.signboard(base, Vector3(x, 2.4, 0.081), "%d" % i, 46)


func _training_loops(line: CourseLine) -> void:
	if not kit.meshes.has(Kit.CIRCUITS):
		return
	var bounds := kit.meshes[Kit.CIRCUITS].get_aabb()
	var extent := bounds.size * 0.5
	var offset := APRON + SKIRT + 3.0 + extent.z
	var field := line.sample(line.length-143, _half).translated_local(Vector3(_inside*offset, 0, 0))
	field = field.rotated_local(Vector3.UP, PI*0.5)
	field.origin.y = _floor_y + 0.02
	# These circuits lie on level ground. On a tight oval the far turn can
	# reach their footprint. Check the entire outline before placing them.
	var frame := field.affine_inverse()
	for centre in line.centres:
		var point := frame * centre
		var gap := Vector2(maxf(absf(point.x)-extent.x, 0), maxf(absf(point.z)-extent.z, 0))
		if gap.length() < APRON + SKIRT + 1.0:
			return
	kit.place(Kit.CIRCUITS, field.translated_local(-bounds.get_center()), 420)


func _home_straight(line: CourseLine, venue: String) -> void:
	# Fit the whole 165 m terrace to the grade. Station metres and physical
	# distances can differ, so measure slope along the world-space tangent.
	var at := line.length - 100.0
	var side := line.outside
	var base := line.sample(at, _half)
	var front := base.translated_local(Vector3(side*11, 0, 0)).rotated_local(Vector3.UP, side*PI*0.5)
	var axis := front.basis.x
	var start := line.sample(at-82.5, _half).origin
	var end := line.sample(at+82.5, _half).origin
	var grade := (end.y - start.y) / axis.dot(end-start)
	var bottom := 0.0
	var top := 0.0
	for m in range(-96, 97, 2):
		var delta := line.sample(at+m, _half).origin - base.origin
		var x := axis.dot(delta)
		if absf(x) <= 84.5:
			var height := delta.y - x*grade
			top = maxf(top, height)
			bottom = minf(bottom, height)
	front.basis.x.y = grade
	front.origin.y += top - 0.035
	_parts.grandstand(front, top - bottom + 0.02, venue)
	var club := line.sample(line.length-58, _half).translated_local(Vector3(side*53, 0, 0))
	_parts.pavilion(club.rotated_local(Vector3.UP, -side*PI*0.5))
