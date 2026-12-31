extends RefCounted

const Access := preload("res://game/main/activities/furniture/furniture_access.gd")
const BookSource := preload("res://game/main/activities/furniture/books/book_source.gd")
const Focus := preload("res://game/main/activities/activity_focus.gd")
const SeatPath := preload("res://game/main/activities/furniture/seat_path.gd")

## Static interaction points in art/academy.scn. Distances are metres in Godot
## axes. Instances share mesh resources, including objects with different names.
const CELL_SIZE := 2.0
const REACH := {"sit": 1.15, "read": 1.31, "eat": 1.25, "rest": 1.42}
const SIDES := [-1.0, 1.0]
# Local cushion height and facing, measured on the packed meshes.
const SEATS := {
	"Garden/bistro chair": [.464, Vector3.FORWARD],
	"Clerk/bentwood chair": [.444, Vector3.RIGHT],
	"Administration/chair": [.444, Vector3.RIGHT],
	"Reader’s chair/bowed back, emerald wool": [.489, Vector3.BACK],
	"Seat": [.489, Vector3.BACK],
	"Reading room/emerald ottoman": [.430, Vector3.BACK],
	"Grandstand • formed shell": [.335, Vector3.FORWARD],
	"Vocal ensemble • folding chair": [.484, Vector3.FORWARD],
	"Folding chair/padded seat and tubular frame": [.499, Vector3.LEFT],
	"Ward stool": [.524, Vector3.BACK],
	"Keyboard bench": [.539, Vector3.FORWARD],
	"High stool": [.524, Vector3.BACK],
	"Raked back/tip-up seat": [.494, Vector3.BACK],
	"Terrace • deck chair": [.392, Vector3.BACK],
	"Trainer/upholstered swivel chair and casters": [.544, Vector3.BACK],
}
# Height, usable span between places, number of places.
const BENCHES := {
	"Waiting bench/waxed bay and fern brocade": [.495, 1.8, 4],
	"Oak slats/reading bench": [.507, 1.4, 3],
	"Infield • team bench": [.461, 1.3, 3],
	"Bench • oiled slats": [.505, 7.15, 12],
	"Slat bench": [.477, 1.35, 3],
	"Stop bench": [.495, 1.35, 3],
	"Bench shelter": [.470, 2.7, 5],
	"Park bench/cast frame and oiled slats": [.529, 1.24, 3],
	"Town/Garden Seat": [.494, 1.21, 3],
	"Lobby seating": [.50, 1.45, 3],
	"Settee/chenille": [.50, 1.45, 3],
	"Gallery bench": [.50, 1.45, 3],
	"Long settee": [.472, 1.3, 3],
}
var _books := BookSource.new()
var spots: Array[Dictionary] = []
# A reading exercise can mark individual volumes in the aisle. All visibility, reach,
# availability and stance checks still apply to these books.
var assigned_books: Array = []
var _grid: Dictionary[Vector2i, Array] = {}
var _previews: Dictionary[int, Dictionary] = {}
var _survey := 0
var _checked_approach := false
var _candidates: Array[Dictionary] = []
var _scores: Array[float] = []


func bind(campus: Node3D) -> void:
	clear_previews()
	spots.clear()
	_grid.clear()
	_books.bind(campus)
	var desks := _desks(campus)
	var meals: Array[MeshInstance3D] = []
	var chairs: Array[Dictionary] = []
	for node in campus.get_children():
		var host := node as MeshInstance3D
		if not host or not host.mesh:
			continue
		var label := host.mesh.resource_name.get_basename().replace("   /   ", "/").replace("  /  ", "/")
		if SEATS.has(label):
			var seat: Array = SEATS[label]
			_add(host, "sit", Vector3.UP * seat[0], seat[1])
		elif BENCHES.has(label):
			var bench: Array = BENCHES[label]
			_row(host, Vector3.UP * bench[0], Vector3.BACK, bench[1], bench[2])
		elif label.ends_with("/Bentwood chair"):
			_add(host, "sit", Vector3.UP * .444, Vector3.RIGHT)
		elif label.begins_with("West ") or label.begins_with("East "):
			_residence(host, label)
		elif label.ends_with("/Exercise books"):
			_display_stack(host, desks)
		elif label.ends_with("/Geometry notes") or label.ends_with("/Stationery"):
			_loose_book(host, 0.0)
		else:
			match label:
				"Counter/swivel stool":
					chairs.append(_add(host, "sit", Vector3.UP * .761, Vector3.FORWARD))
				"Seat/curved ash, rose cushion":
					chairs.append(_add(host, "sit", Vector3(0, .486, .024), Vector3.BACK))
				"Ash chair/buttoned velvet":
					chairs.append(_add(host, "sit", Vector3(0, .506, .021), Vector3.BACK))
				"Salon/four-seat window booth":
					for side in SIDES:
						chairs.append(_add(host, "sit", Vector3(.409 * side, .49, -.663), Vector3.BACK))
				"Grilled salmon • lemon and ume", "Vegetable curry • salad", "Rolled omelette • fruit":
					meals.append(host)
				"Study/bound volumes", "Study/field journal", "Study/botanical plates", "Study/pacing charts":
					if str(host.get_meta("source_name", "")).begins_with("Library   /   returns"):
						_loose_book(host, -.95 if host.global_position.x > 0 else -1.058)
					else:
						_loose_book(host, -.788)
				"Garden/reading pile":
					_loose_book(host, -.804)
				"Stacks/double bay in ash", "Rare volumes", "Bound periodicals", "Reference shelf":
					for side in SIDES:
						_bookcase(host, Vector3(.556 * side, .98, .3), Vector3.FORWARD)
				"Fitness • change bench":
					_row(host, Vector3.UP * .525, Vector3.RIGHT, 2.48, 5)
				"Council/president’s arched chair":
					_add(host, "sit", Vector3(0, .567, -3.1), Vector3.BACK)
				"Rehearsal • upright piano with bench":
					_add(host, "sit", Vector3(0, .54, .845), Vector3.FORWARD)
				"Coach/contoured moquette seat", "Driver/adjustable seat":
					_add(host, "sit", Vector3(.22, .504, 0), Vector3.RIGHT)
				"Ward/linen and enamel":
					var ward := _add(host, "rest", Vector3.UP * .747, Vector3.BACK)
					ward.approach = host.to_global(Vector3.RIGHT * 1.0)
	_assign_meals(meals, chairs)
	SeatPath.add_missing_collision(campus, spots)


# Classroom workbooks live inside a closed-sided steel well. Put the existing
# stack on the matching empty worktop before the first frame. On occupied
# desks the accessible journal or notebook is a separate source.
func _desks(campus: Node3D) -> Dictionary:
	var desks := {}
	var occupied := {}
	for node in campus.get_children():
		if not node is MeshInstance3D:
			continue
		var label: String = node.get_meta("source_name", "")
		var key := label.get_slice("  /  ", 0)
		if label.ends_with("  /  Writing desk"):
			desks[key] = node
			SeatPath.mark_desk(node)
		elif label.ends_with("  /  Geometry notes") or label.ends_with("  /  Stationery"):
			occupied[key] = true
	for key in occupied:
		desks.erase(key)
	return desks


func _display_stack(host: MeshInstance3D, desks: Dictionary) -> void:
	var label: String = host.get_meta("source_name", "")
	var desk: MeshInstance3D = desks.get(label.get_slice("  /  ", 0))
	if not desk or not desk.visible:
		return
	var top := desk.to_global(Vector3.UP * desk.get_aabb().end.y)
	# A second scan of this instance must keep the existing placement.
	if is_equal_approx(host.global_position.y + host.get_aabb().position.y, top.y + .0005):
		_loose_book(host, desk.global_position.y - host.global_position.y)
		return
	var offset := host.global_position - desk.global_position
	if offset.slide(Vector3.UP).length() > .14:
		return
	# Present the top volume on the aisle side, fully supported by the top.
	var prior := host.transform
	var stack := host.get_aabb()
	var aisle := desk.get_aabb().end.z + stack.position.z - .094
	host.global_transform = desk.global_transform.rotated_local(Vector3.UP, PI).translated_local(Vector3.FORWARD * aisle)
	host.global_position.y = top.y - stack.position.y + .0005
	var next := host.get_index() + 1
	if next < host.get_parent().get_child_count():
		var body := host.get_parent().get_child(next)
		if body is StaticBody3D and body.transform.is_equal_approx(prior):
			body.transform = host.transform
	_loose_book(host, desk.global_position.y - host.global_position.y)


func clear_previews() -> void:
	_previews.clear()


func begin_preview() -> void:
	_survey += 1
	_checked_approach = false


# Rank with the live heading before any ray or capsule sweep. Equal scores
# retain grid order. A command bypasses both the preview budget and cache.
func nearest(player: CharacterBody3D, forward: Vector3, only_slot := -1, preview := false) -> Dictionary:
	var origin := player.global_position
	var cell := _cell(origin)
	_candidates.clear()
	_scores.clear()
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var key := cell + Vector2i(dx, dz)
			if not _grid.has(key):
				continue
			for spot: Dictionary in _grid[key]:
				if only_slot >= 0 and spot.slot != only_slot:
					continue
				if not is_instance_valid(spot.host) or not spot.host.mesh or absf(origin.y - spot.floor) > .34:
					continue
				var delta: Vector3 = (spot.marker - origin).slide(Vector3.UP)
				var distance := delta.length()
				if distance > REACH[spot.kind] or not spot.host.is_visible_in_tree():
					continue
				var direction := delta.normalized()
				if spot.get("shelf", false) and direction.dot(spot.forward) < .45:
					continue
				var rank := Focus.rank(delta, forward)
				# Favor the usable thing on the table over the chair below it.
				match spot.kind:
					"read":
						rank = distance - 3.0 if spot.book in assigned_books else rank - .35
					"rest": rank -= .22
					"eat":
						if Access.has_meal(spot):
							# Use the tray shown by the prompt. Scoring its chair
							# instead masks the empty place behind it down the aisle.
							var tray: Vector3 = (spot.tray.global_position - origin).slide(Vector3.UP)
							var alignment := tray.normalized().dot(forward)
							# If both the tray and the seat lie ahead, prefer the
							# served place even behind an empty chair in the row.
							var aimed := smoothstep(.78, .93, alignment)
							var serving := Focus.rank(tray, forward)
							rank = lerpf(serving, minf(serving, rank) - .84, aimed)
				if not spot.host.global_transform.is_equal_approx(spot.frame):
					continue
				var index := _scores.bsearch(rank, false)
				_candidates.insert(index, spot)
				_scores.insert(index, rank)
	for i in _candidates.size():
		var candidate: Dictionary = _candidates[i]
		var usable := _preview(player, candidate) if preview else Access.approach(player, candidate)
		if usable:
			usable.score = _scores[i]
			return usable
	return {}


# Limit prompts to one fresh approach per tick, including the focus hold.
# Keep only the marker for a nearby stance. A cached path could start on
# the wrong side of an armrest and must never reach FurnitureActivity.
func _preview(player: CharacterBody3D, spot: Dictionary) -> Dictionary:
	if spot.kind == "read" and not spot.book.available():
		return {}
	var at := player.global_position
	var served: bool = spot.kind == "eat" and Access.has_meal(spot)
	var saved: Dictionary = _previews.get(spot.slot, {})
	if saved and _survey - saved.tick < 6 and at.distance_squared_to(saved.at) < .14 * .14 \
			and saved.served == served and saved.mask == player.collision_mask:
		return saved.marker.duplicate()
	if _checked_approach:
		return {}
	_checked_approach = true
	# Table clearance depends on the seat, independently of where the
	# runner stands. Discard it on use, rebind or a change of mask.
	var clearance: Dictionary = saved.get("clearance", {})
	if not clearance or _survey - clearance.tick >= 60 or saved.mask != player.collision_mask:
		clearance = {"tick": _survey}
	var marker := Access.approach(player, spot, clearance)
	marker.erase("route")
	marker.erase("stance")
	if _previews.size() >= 16 and not saved:
		_previews.erase(_previews.keys()[0])
	_previews[spot.slot] = {"tick": _survey, "at": at, "served": served,
			"mask": player.collision_mask, "marker": marker.duplicate(), "clearance": clearance}
	return marker


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL_SIZE), floori(p.z / CELL_SIZE))


func _add(host: MeshInstance3D, kind: String, local: Vector3, facing: Vector3, base := 0.0) -> Dictionary:
	var point := host.to_global(local)
	var forward := (host.global_basis * facing).normalized()
	var floor_y := host.to_global(Vector3.UP * base).y
	var approach := point - forward * .75
	approach.y = floor_y
	var spot := {
		"host": host, "kind": kind, "point": point, "forward": forward,
		"floor": floor_y, "approach": approach,
	}
	spot.slot = spots.size()
	spot.frame = host.global_transform
	spot.node = host
	spot.marker = point
	if kind == "read":
		if not _books.resolve(spot):
			return {}
		spot.node = spot.book.host
		spot.marker = spot.point
		if spot.book.upright:
			spot.marker = spot.book.transform * (Vector3.LEFT * spot.book.size.x * .5)
		spot.approach = spot.marker - spot.forward * .75
		spot.approach.y = floor_y
	spots.append(spot)
	var cell := _cell(spot.marker)
	if not _grid.has(cell):
		_grid[cell] = []
	_grid[cell].append(spot)
	return spot


func _row(host: MeshInstance3D, center: Vector3, facing: Vector3, span: float, count: int) -> void:
	for i in count:
		var offset := (float(i) / (count - 1) - .5) * span
		var place := center + Vector3.UP.cross(facing) * offset
		var spot := _add(host, "sit", place, facing)
		spot.approach = host.to_global(Vector3(place.x, 0, place.z) + facing * .8)


func _bookcase(host: MeshInstance3D, local: Vector3, facing: Vector3) -> void:
	_add(host, "read", local, facing)


func _loose_book(host: MeshInstance3D, base: float) -> void:
	var spot := _add(host, "read", host.get_aabb().get_center(), Vector3.FORWARD, base)
	if spot:
		spot.loose = true


func _assign_meals(meals: Array[MeshInstance3D], chairs: Array[Dictionary]) -> void:
	# Chair jitter and rotations vary by place in the dining halls. Pair the
	# actual serving with the nearest unclaimed place facing it on this level.
	for tray in meals:
		var best := {}
		var score := .32
		for chair in chairs:
			if chair.kind != "sit" or absf(tray.global_position.y - chair.point.y - .28) > .06:
				continue
			var offset: Vector3 = tray.global_position - chair.point - chair.forward * .43
			offset.y = 0.0
			if offset.length() < score:
				best = chair
				score = offset.length()
		if not best.is_empty():
			best.kind = "eat"
			best.tray = tray
			best.tray_frame = tray.global_transform
			best.serving = tray.mesh


func _residence(host: MeshInstance3D, label: String) -> void:
	# Each bedroom is baked as one linked mesh. Reconstruct the local placements
	# from tools/tracen/lodgings/residences.py before applying the room's full transform.
	if label.contains("/Single/"):
		var s := 1.0 if label.ends_with("/Botany") else -1.0
		_bed(host, Vector3(s * 1.603, .62, -1.546))
		_add(host, "sit", Vector3(-s * 1.378, .522, -1.462), -s * Vector3.RIGHT)
		_add(host, "read", Vector3(s * .189, .97, -.57), Vector3.BACK)
	elif label.ends_with("/Twin/gallery rooms"):
		for s in SIDES:
			_bed(host, Vector3(s * 1.681, .62, -1.495))
			_add(host, "sit", Vector3(s * 1.284, .522, -3.335), s * Vector3.RIGHT)
			_add(host, "read", Vector3(s * 1.753, .849, -4.044), s * Vector3.RIGHT)
	elif label.ends_with("/Wrought beds, rugs, cushions and woven linens"):
		for s in SIDES:
			_bed(host, Vector3(s * 1.725, .65, -1.186))
	elif label.ends_with("/Maple desks, stationery, books and art"):
		for s in SIDES:
			_add(host, "sit", Vector3(s * 1.317, .476, -3.25), s * Vector3.RIGHT)
			_add(host, "read", Vector3(s * 1.953, .96, -2.85), s * Vector3.RIGHT)
	elif label.ends_with("/Study/library alcove"):
		for s in SIDES:
			for t in SIDES:
				_bookcase(host, Vector3(s * 1.68, 1.03, -2.0 + t * .6), s * Vector3.RIGHT)
				_add(host, "sit", Vector3(s * .554, .507, -2.251 - t * .729), t * Vector3.BACK)
	elif label.ends_with("/Refectory/dining places and warming counters"):
		for x in [-4.666, -7.623, -10.56]:
			for s in SIDES:
				for t in SIDES:
					_add(host, "sit", Vector3(x + s * .519, .507, -2.173 - t * .827), t * Vector3.BACK)
	elif label.ends_with("/Garden/benches, stone borders, timber tubs and lanterns"):
		for s in SIDES:
			for z in [-15.68, -25.37]:
				_row(host, Vector3(s * 3.137, .50, z), -s * Vector3.RIGHT, 1.4, 3)
			_row(host, Vector3(s * 10.357, .50, 3.289), Vector3.BACK, 1.4, 3)
	elif label.ends_with("/Shared lounge/cinema, reading rug and noticeboard"):
		_row(host, Vector3(9.851, .516, -3.928), Vector3.BACK, 1.4, 3)
		_row(host, Vector3(11.722, .516, -2.176), Vector3.LEFT, 1.4, 3)
		for point in [Vector3(4.34, .518, -1.491), Vector3(5.265, .518, -1.554),
				Vector3(6.239, .518, -2.57), Vector3(4.57, .518, -3.739), Vector3(3.481, .518, -2.775)]:
			_add(host, "sit", point, point.direction_to(Vector3(4.855, .518, -2.565)))


func _bed(host: MeshInstance3D, local: Vector3) -> void:
	var spot := _add(host, "rest", local, Vector3.FORWARD)
	spot.approach = host.to_global(Vector3(signf(local.x) * .61, 0, local.z))
