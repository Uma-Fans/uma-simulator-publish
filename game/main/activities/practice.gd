extends Node3D

const I18n := preload("res://game/main/i18n/i18n.gd")
const LANE: Dictionary = preload("res://game/main/career/workouts/venue_data.gd").CURRENT.sprint
const START := Vector3(LANE.marks[0].x,LANE.marks[0].y,LANE.marks[0].z)
const LENGTH: float = LANE.marks[-1].x - LANE.marks[0].x
const HALF_WIDTH: float = LANE.halfWidth
const NAVY := Color("18334d")
const MINT := Color("38cfb0")
const AMBER := Color("ffb747")
const WHITE := Color("fff8e9")

enum Trial { OFF, READY, RUNNING, FINISHED }
var trial := Trial.OFF
var elapsed := 0.0
var _stripe: MeshInstance3D


func _ready() -> void:
	# Flat turf on the south straight, well inside the course rails.
	for meter: float in [0.0, LENGTH*.25, LENGTH*.5, LENGTH*.75, LENGTH]:
		var mark := START + Vector3.RIGHT * meter
		var tint := MINT if meter == 0 else AMBER
		for side: int in [-1, 1]:
			var edge := mark + Vector3.BACK * HALF_WIDTH * side
			_block(edge + Vector3.UP * 0.17, Vector3(0.095, 0.34, 0.095), NAVY)
			_block(edge + Vector3.UP * 0.34, Vector3(0.105, 0.14, 0.105), tint)
		if meter == 0 or meter == LENGTH:
			var line := _block(mark + Vector3.UP * 0.006, Vector3(0.085, 0.008, HALF_WIDTH * 2), WHITE)
			if meter == 0:
				_stripe = line


func _block(at: Vector3, extent: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = extent
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	box.material = paint
	part.mesh = box
	part.position = at
	add_child(part)
	return part


func matches_lane(lane: Dictionary) -> bool:
	if not is_instance_valid(_stripe) or not _stripe.is_visible_in_tree():
		return false
	var start: Dictionary = lane.marks[0]
	var finish: Dictionary = lane.marks[-1]
	return _stripe.global_position.distance_to(Vector3(start.x,start.y+.006,start.z)) < .001 \
			and to_global(START + Vector3.RIGHT*LENGTH).distance_to(Vector3(finish.x,finish.y,finish.z)) < .001 \
			and HALF_WIDTH == lane.halfWidth


func nearby(at: Vector3) -> Dictionary:
	if trial != Trial.OFF or not near_start(at) or not is_instance_valid(_stripe) or not _stripe.is_visible_in_tree():
		return {}
	var point := _stripe.global_position
	point.z = at.z
	return {"kind": "track", "node": _stripe, "point": point}


func near_start(at: Vector3) -> bool:
	return absf(at.z - START.z) < HALF_WIDTH and absf(at.y - START.y) < 0.25 and at.x >= START.x - 1.5 and at.x <= START.x + 0.035


func update(before: Vector3, after: Vector3, delta: float) -> void:
	if trial == Trial.FINISHED and after.distance_to(START + Vector3.RIGHT * LENGTH) > 7.0:
		trial = Trial.OFF
	if trial != Trial.READY and trial != Trial.RUNNING:
		return
	if absf(after.z - START.z) > HALF_WIDTH or after.x < START.x - 1.5:
		trial = Trial.OFF
		return
	if trial == Trial.READY and after.x > START.x:
		trial = Trial.RUNNING
		elapsed = -delta * clampf(inverse_lerp(before.x, after.x, START.x), 0.0, 1.0) if before.x != after.x else 0.0
	if trial == Trial.RUNNING:
		if after.x >= START.x + LENGTH:
			elapsed += delta * inverse_lerp(before.x, after.x, START.x + LENGTH)
			trial = Trial.FINISHED
		else:
			elapsed += delta


func clock(at: Vector3) -> String:
	match trial:
		Trial.READY:
			return I18n.t("campus.trial.ready")
		Trial.RUNNING:
			return "%d / 100 m    •    %.2f s" % [maxf(0.0, at.x - START.x), elapsed]
		Trial.FINISHED:
			return I18n.t("campus.trial.finish", [elapsed])
	return ""
