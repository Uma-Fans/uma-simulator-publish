# Exercise all real campus slots at --headless --fixed-fps 60.
extends "res://tools/walk/walk_driver.gd"

const CycleGeometry := preload("res://game/main/activities/cycling/cycle_geometry.gd")
const EquipmentIndex := preload("res://game/main/activities/equipment_index.gd")
const Football := preload("res://game/main/activities/football/football.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Ground := preload("res://game/main/player/ground.gd")
const Pool := preload("res://game/main/activities/swimming/pool.gd")
const Riding := preload("res://game/main/activities/cycling/riding.gd")
const DT := 1.0 / 60.0

var equipment := EquipmentIndex.new()
var ground := Ground.new()
var gait := Gait.new()
var facing := Node3D.new()
var riding: Riding
var campus: Node3D
var checked: Dictionary[Mesh, bool] = {}


func _run() -> void:
	campus = preload("res://game/main/campus/region_index.gd").instantiate()
	root.add_child(campus)
	equipment.bind(campus)
	# Use the game's capsule dimensions without the keyboard controller.
	player = CharacterBody3D.new()
	player.collision_layer = 2
	player.floor_snap_length = 0.24
	player.floor_max_angle = 0.92
	var shape := CapsuleShape3D.new()
	shape.radius = 0.255
	shape.height = 1.58
	var capsule := CollisionShape3D.new()
	capsule.name = "Capsule"
	capsule.position.y = 0.79
	capsule.shape = shape
	player.add_child(capsule)
	player.add_child(facing)
	root.add_child(player)
	var pool := Pool.new(player, facing, gait)
	pool.bind(campus)
	riding = Riding.new(player, facing, gait, ground, pool)
	await _ticks(32)
	_check(equipment.nearest(player, Vector3.BACK).is_empty(), "empty ground offers no equipment")
	_check(equipment.bikes.size() == 45, "four shelters and five fixed cycles")
	# A sightline clears the low rack here but the rider cannot step through it.
	player.global_position = Vector3(-42.66171, 0.0595, -10.03305)
	var rack := equipment.nearest(player, Vector3(0.642788, 0, -0.766044))
	_check(rack.is_empty() or riding.start(rack), "no blocked mount offered behind rack")
	riding.reset()
	_tight_rack()
	var trainers := 0
	for bike in equipment.bikes:
		if bike.stationary:
			trainers += 1
		_cycle(bike)
		await physics_frame
	_check(trainers == 5, "fitness room has five fixed cycles")
	await _football()
	print("Equipment: %d/%d passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _tight_rack() -> void:
	# The usual 42 cm arc catches a stand here. A smaller step clears it.
	var at := Vector3(-39.0575, 0.0595, -9.764)
	player.global_position = at
	var spot := equipment.nearest(player, Vector3.FORWARD)
	_check(riding.start(spot), "take bike beside a low stand")
	if not riding.active:
		return
	var clear := true
	var lateral := 0.0
	for i in 41:
		_ride(1)
		lateral = maxf(lateral, absf(player.global_position.x - at.x))
		clear = clear and _fits(player.global_position)
	_check(clear and lateral > 0.28, "step around the wheel without touching the next stand")
	riding.reset()


func _cycle(bike: EquipmentIndex.Cycle) -> void:
	var origin := bike.global_position
	var label := "%s at %s" % [bike.finish, origin]
	player.position = origin + Vector3.FORWARD * (0.6 if bike.stationary else 1.27)
	player.velocity = Vector3.ZERO
	facing.rotation.y = 0.0
	ground.reset()
	for i in 4:
		ground.move(player, Vector3.ZERO, DT, gait, true)
	var spot := equipment.nearest(player, facing.basis.z)
	bike.source.hide()
	_check(equipment.nearest(player, facing.basis.z).get("node") != bike and not riding.start(spot),
			"no hidden target " + label)
	bike.source.show()
	bike.source.global_position += 3.0 * Vector3.FORWARD
	_check(equipment.nearest(player, facing.basis.z).get("node") != bike and not riding.start(spot),
			"no stale target " + label)
	bike.source.global_position = origin
	_check(spot.get("node") == bike and riding.start(spot), "approach " + label)
	if not riding.active:
		return
	if not checked.has(bike.source.mesh):
		_check_mesh(bike, spot.marker)
		checked[bike.source.mesh] = true
	_ride(19)
	if not bike.stationary:
		_check(absf(player.position.x - origin.x) > 0.36, "step around front wheel " + label)
	_ride(25)
	_check(riding.mounted() and bike.visible and not bike.source.visible, "mounted " + label)
	_check(not bike.collider or bike.collider.collision_layer == 0, "no ghost collider " + label)
	var crank := riding.crank
	var wheel: Basis = bike.get_node("FRONT").basis
	var axle: Basis = bike.get_node("CRANK").basis
	_ride(62, Vector3.FORWARD)
	_check(not wheel.is_equal_approx(bike.get_node("FRONT").basis)
			and (bike.stationary or bike.get_node("FRONT").basis.is_equal_approx(bike.get_node("REAR").basis)),
			"rolling wheels or flywheel " + label)
	_check(crank != riding.crank and not axle.is_equal_approx(bike.get_node("CRANK").basis), "cranks " + label)
	for side in [1.0, -1.0]:
		var pedal: MeshInstance3D = bike.get_node("LEFT" if side > 0 else "RIGHT")
		_check(pedal.get_blend_shape_value(0) == 1.0 and pedal.basis.is_equal_approx(Basis.IDENTITY)
				and (pedal.position + Vector3.UP * CycleGeometry.PLATFORM).is_equal_approx(CycleGeometry.pedal(side, riding.crank)),
				"level platform tracks shoe " + label)
	riding.release()
	_ride(92)
	_check(not riding.active and bike.get_parent() == campus and bike.source.visible, "parked " + label)
	if riding.active:
		riding.reset()
		return
	var parked := bike.global_position
	_check(_fits(player.global_position), "clear dismount " + label)
	if bike.stationary:
		_check(origin.is_equal_approx(parked), "fixed base " + label)
	else:
		_check(parked.z < origin.z - 2.0, "clear path out of " + label)
		_check(bike.source.global_basis.x.dot(bike.global_basis.z) > 0.99, "park heading " + label)
	_check(parked.is_equal_approx(bike.source.global_position), "mesh location " + label)
	if bike.collider:
		_check(bike.collider.collision_layer == 1 and bike.collider.global_transform.is_equal_approx(
				bike.source.global_transform), "restored collider " + label)
	var back := equipment.nearest(player, player.position.direction_to(parked))
	_check(back.get("node") == bike and riding.start(back), "same bike after dismount " + label)
	_ride(12)
	riding.reset()
	_check(bike.source.visible and parked.is_equal_approx(bike.global_position), "reset " + label)


func _check_mesh(bike: EquipmentIndex.Cycle, marker: Vector3) -> void:
	var source := bike.source
	var saddle := source.to_local(marker)
	_check(absf(_top(source.mesh, saddle, false) - saddle.y) < 0.003, "prompt on saddle " + bike.finish)
	var bounds := AABB(saddle, Vector3.ZERO)
	var count := 0
	var same := true
	for piece: MeshInstance3D in bike.get_children():
		var data := piece.mesh.surface_get_arrays(0)
		var transform := source.global_transform.affine_inverse() * piece.global_transform
		for v in transform * data[Mesh.ARRAY_VERTEX]:
			bounds = bounds.expand(v)
		count += data[Mesh.ARRAY_INDEX].size()
		same = same and piece.mesh.surface_get_material(0) == source.mesh.surface_get_material(0)
		same = same and piece.get_blend_shape_value(0) == 0.0
	_check(same and count == source.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()
			and bounds.position.distance_to(source.get_aabb().position) < 0.0001
			and bounds.end.distance_to(source.get_aabb().end) < 0.0001, "map geometry on first frame " + bike.finish)
	var frame: Mesh = bike.get_node("FRAME").mesh
	_check(absf(_top(frame, CycleGeometry.SADDLE) - CycleGeometry.SADDLE.y) < 0.001, "seat contact " + bike.finish)
	for side in [1.0, -1.0]:
		var grip := CycleGeometry.grip(side)
		var radius := _top(frame, grip) - grip.y
		_check(radius > 0.014 and radius < 0.025, "hand on grip " + bike.finish)
		var pedal: Mesh = bike.get_node("LEFT" if side > 0 else "RIGHT").mesh
		_check(absf(_top(pedal, Vector3.UP * CycleGeometry.PLATFORM) - CycleGeometry.PLATFORM) < 0.001, "sole on pedal " + bike.finish)


# Probe the triangles themselves, away from the exact seam of symmetric pieces.
func _top(mesh: Mesh, at: Vector3, fitted := true) -> float:
	var data := mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	if fitted:
		data = mesh.surface_get_blend_shape_arrays(0)[0]
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var height := -INF
	var point := at + Vector3(0.001, 0, 0.0001)
	for i in range(0, indices.size(), 3):
		var hit = Geometry3D.segment_intersects_triangle(point + Vector3.UP * 0.1, point - Vector3.UP * 0.1,
				v[indices[i]], v[indices[i+1]], v[indices[i+2]])
		if hit != null:
			height = maxf(height, hit.y)
	return height


func _ride(ticks: int, direction := Vector3.ZERO) -> void:
	for i in ticks:
		if not riding.active:
			return
		riding.tick(DT, Vector2.ZERO, direction)


func _football() -> void:
	_check(equipment.balls.size() == 14, "eight field and six indoor balls")
	var stored := 0
	for child in campus.get_children():
		if child is MeshInstance3D and child.visible and child.get_meta("source_name", "").begins_with("Soccer ball"):
			stored += 1
	_check(stored == 40, "balls inside storage cages stay in place")
	var shot: Football
	for ball in equipment.balls:
		_check(ball.skin.get_parent() == ball and ball.skin.get_meta("source_name", "").begins_with("Soccer ball")
				and ball.skin.global_position.is_equal_approx(ball.global_position), "original ball mesh moves with body")
		_check(_reachable(ball), "can approach ball at " + str(ball.global_position))
		if ball.global_position.distance_to(Vector3(-148.42, 0.135, -56.587)) < 0.1:
			shot = ball
	_check(shot != null, "ball on west practice pitch")
	if not shot:
		return
	var before := shot.global_position
	player.global_position = before - Vector3.UP * Football.RADIUS - Vector3.BACK * 0.58
	var spot := equipment.nearest(player, Vector3.BACK)
	_check(spot.get("node") == shot and spot.marker == before, "prompt follows loose ball")
	shot.skin.hide()
	_check(equipment.nearest(player, Vector3.BACK).get("node") != shot, "no hidden ball target")
	shot.skin.show()
	shot.kick(Vector3.BACK + Vector3.UP * 0.23, 8.0)
	_check(equipment.nearest(player, Vector3.BACK).get("node") != shot, "no moving ball target")
	await _ticks(430)
	var travel := shot.global_position.distance_to(before)
	print("Low shot travelled %.2f m" % travel)
	_check(travel > 5.0 and shot.linear_velocity.length() < 0.1, "kick and settle")
	_check(_reachable(shot), "same ball is available again after the shot")


func _reachable(ball: Football) -> bool:
	var at := ball.global_position - Vector3.UP * Football.RADIUS
	var space := player.get_world_3d().direct_space_state
	for i in 16:
		var forward := Vector3.BACK.rotated(Vector3.UP, TAU * i / 16)
		var stance := at - forward * 0.58
		var ray := PhysicsRayQueryParameters3D.create(stance + Vector3.UP * 0.09,
				stance - Vector3.UP * 0.12, player.collision_mask)
		var hit := space.intersect_ray(ray)
		if not hit or not _fits(hit.position):
			continue
		player.global_position = hit.position
		if equipment.nearest(player, forward).get("node") == ball:
			return true
	return false


func _fits(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = player.get_node("Capsule").shape
	query.collision_mask = player.collision_mask
	query.transform.origin = at + Vector3.UP * 0.82
	return player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
