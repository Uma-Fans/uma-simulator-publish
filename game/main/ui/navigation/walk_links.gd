## Multi-source directions back to the verified walks. Each cell has a direction
## (or a final road index) and a ground height. Only occupied upper cells ship.
extends Resource

const Map := preload("res://game/main/ui/navigation/campus_map.gd")
const Surface := preload("res://game/main/ui/navigation/walk_surface.gd")
const FILE := "res://art/ui/campus-walks.res"
const SIZE := 1280
const CELL := .5
const MID := Vector2(SIZE * .5, SIZE * .5)
const AREA := SIZE * SIZE
const RISE := 2.0
const STEPS := [1, -1, SIZE, -SIZE, SIZE + 1, -SIZE - 1, SIZE - 1, 1 - SIZE]
const LAYERS := [0, -AREA, AREA]
const ROAD := 1 + 8 * 3

@export_storage var directions := PackedByteArray()
@export_storage var heights := PackedByteArray()
@export_storage var upper := PackedInt32Array()
@export_storage var road_hash: int


static func index(point: Vector2) -> int:
	var p := Vector2i(((point - Map.CENTER) / CELL + MID).round())
	return p.x + p.y * SIZE if p.x >= 0 and p.y >= 0 and p.x < SIZE and p.y < SIZE else -1


static func layer(level: float) -> int:
	return maxi(0, floori(snappedf(level, .04) / RISE))


static func world(id: int) -> Vector2:
	@warning_ignore("integer_division")
	return Map.CENTER + (Vector2(id % SIZE, (id % AREA) / SIZE) - MID) * CELL


func height(id: int) -> float:
	@warning_ignore("integer_division")
	return heights[_slot(id)] * .04 - 2.0 + (id / AREA) * RISE


func _slot(id: int) -> int:
	if id < AREA:
		return id
	var i := upper.bsearch(id)
	return AREA + i if i < upper.size() and upper[i] == id else -1


func attach(pos: Vector2, level: float, surface: Surface) -> PackedInt32Array:
	var start := index(pos)
	if start < 0:
		return []
	# The nearest cell can be across a railing, a door or a stair lip.
	for step: int in [0] + STEPS:
		if start + step < 0 or start + step >= AREA:
			continue
		var q := world(start + step)
		if pos.distance_to(q) > 1.1:
			continue
		var h := await surface.connection(pos, level, q)
		if not is_finite(h):
			continue
		var cell := start + step + layer(h) * AREA
		var slot := _slot(cell)
		if slot >= 0 and directions[slot] and absf(h - height(cell)) < .1:
			return _trace(cell)
	return []


func _trace(cell: int) -> PackedInt32Array:
	var cells := PackedInt32Array()
	while cell >= 0:
		var slot := _slot(cell)
		if slot < 0 or not directions[slot]:
			break
		cells.append(cell)
		var code := directions[slot]
		if code >= ROAD:
			return cells
		@warning_ignore("integer_division")
		cell += STEPS[(code - 1) % 8] + LAYERS[(code - 1) / 8]
	return []


## Skip grid corners only after another capsule sweep on the same floor.
func simplify(cells: PackedInt32Array, pos: Vector2, level: float, surface: Surface) -> PackedVector2Array:
	var path := PackedVector2Array([pos])
	var i := 0
	while i < cells.size():
		var j := mini(i + 32, cells.size() - 1)
		while true:
			var h := await surface.connection(path[-1], level, world(cells[j]))
			if absf(h - height(cells[j])) < .10:
				level = h
				break
			if j == i:
				return []
			j = (i + j) >> 1
		path.append(world(cells[j]))
		i = j + 1
	return path
