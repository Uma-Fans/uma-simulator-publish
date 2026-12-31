extends RefCounted

const BoardingPath := preload("res://game/main/activities/cycling/boarding_path.gd")
const Cycle := preload("res://game/main/activities/cycling/cycle.gd")
const CycleMesh := preload("res://game/main/activities/cycling/cycle_mesh.gd")
const Focus := preload("res://game/main/activities/activity_focus.gd")
const Football := preload("res://game/main/activities/football/football.gd")
const KickPose := preload("res://game/main/activities/football/kick_pose.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const TRAINER := "Cardio • belt-drive cycle"

var bikes: Array[Cycle] = []
var balls: Array[Football] = []
var west_goals: Array[MeshInstance3D] = []
var _layouts: Dictionary[Mesh, CycleMesh] = {}


# Bind once to the instantiated art/academy.scn. The campus packer places
# each broad-surface collider, if present, directly after its source mesh.
func bind(campus: Node3D) -> void:
	var cages: Array[MeshInstance3D] = []
	var footballs: Array[MeshInstance3D] = []
	var variants: Dictionary[Mesh, String] = {}
	var names: PackedStringArray = campus.get_meta("material_names")
	for source in campus.get_children():
		if not source is MeshInstance3D:
			continue
		var label: String = source.get_meta("source_name", "")
		if label == "West goal   /   tied backstop":
			west_goals.append(source)
		elif label.begins_with("Soccer ball"):
			footballs.append(source)
		elif label.begins_with("Kit cage"):
			cages.append(source)
		elif label.begins_with("City bicycle") or label.begins_with("Commuter") or label.begins_with(TRAINER):
			var stationary := label.begins_with(TRAINER)
			if not variants.has(source.mesh):
				variants[source.mesh] = "Cardio" if stationary else _paint(source.mesh, names)
			_attach_bike(campus, source, stationary, variants[source.mesh])
	for source in footballs:
		if not _stored(source, cages):
			_attach_ball(campus, source)


func _paint(mesh: Mesh, names: PackedStringArray) -> String:
	var uv: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	for coord in uv:
		var label := names[int(coord.x)]
		if label.begins_with("Frame • "):
			return label.trim_prefix("Frame • ")
	return ""


func _attach_bike(campus: Node3D, source: MeshInstance3D, fixed: bool, finish: String) -> void:
	var bike := Cycle.new()
	bike.source = source
	if not _layouts.has(source.mesh):
		_layouts[source.mesh] = CycleMesh.new(fixed)
	bike.layout = _layouts[source.mesh]
	bike.finish = finish
	bike.stationary = fixed
	var next := source.get_index() + 1
	if next < campus.get_child_count():
		var body := campus.get_child(next)
		if body is StaticBody3D and body.transform.is_equal_approx(source.transform):
			bike.collider = body
	campus.add_child(bike)
	bike.global_transform = bike.parked_transform()
	bikes.append(bike)


func _stored(source: MeshInstance3D, cages: Array[MeshInstance3D]) -> bool:
	for cage in cages:
		if cage.get_aabb().has_point(cage.to_local(source.global_position)):
			return true
	return false


func _attach_ball(campus: Node3D, source: MeshInstance3D) -> void:
	var ball := Football.new()
	ball.skin = source
	ball.transform = source.transform
	campus.add_child(ball)
	# Give the actual map node a physics parent, preserving its mesh and finish.
	source.reparent(ball, false)
	var radius := source.get_aabb().size.y * 0.5
	source.transform = Transform3D.IDENTITY.scaled(Vector3.ONE * (Football.RADIUS / radius))
	balls.append(ball)


func nearest(player: CharacterBody3D, forward: Vector3, pose: Pose = null, practice_ball: Football = null,
		practice_aim := Vector3.ZERO, only: Node3D = null) -> Dictionary:
	var best := INF
	var result := {}
	for bike in bikes:
		if only and bike != only:
			continue
		if not is_instance_valid(bike) or not is_instance_valid(bike.source) or bike.visible or not bike.source.is_visible_in_tree():
			continue
		var at := bike.source.global_position
		var score := _score(player, forward, at, 1.5, 0.84, bike.collider)
		if score < best:
			var parked := bike.parked_transform()
			var arc := BoardingPath.boarding_arc(player, player.global_position, parked, bike.collider)
			if not arc.is_finite():
				continue
			best = score
			var saddle := Vector3(0, 1.054, 0.316) if bike.stationary else Vector3(-0.269, 0.97, 0)
			result = {"kind": "bike", "marker": bike.source.to_global(saddle), "point": at,
					"forward": parked.basis.z, "arc": arc, "node": bike, "stationary": bike.stationary}
	for ball in balls:
		if only and ball != only:
			continue
		if not is_instance_valid(ball) or not is_instance_valid(ball.skin) or not ball.skin.is_visible_in_tree():
			continue
		if ball.linear_velocity.length_squared() > 0.01:
			continue
		var at := ball.global_position - Vector3.UP * Football.RADIUS
		# The marked ball can also be approached laterally between shots. Its impulse
		# will be aimed with the camera. Keep the same distance, clearance and foot checks.
		var approach := (at - player.global_position).slide(Vector3.UP).normalized() if ball == practice_ball else forward
		var score := _score(player, approach, at, 1.05, 0.23)
		if ball == practice_ball:
			score -= 1.5
		if score < best:
			var to_ball := (at - player.global_position).slide(Vector3.UP)
			var aim := to_ball.normalized() if to_ball.length() > 0.15 else forward
			if ball == practice_ball and not practice_aim.is_zero_approx():
				aim = practice_aim
			if pose and pose.rig and not _can_kick(player, pose, ball, aim):
				continue
			best = score
			result = {"kind": "kick", "marker": ball.global_position, "point": at, "node": ball,
					"forward": aim}
	if result:
		result.score = best
	return result


func _score(player: CharacterBody3D, forward: Vector3, at: Vector3, reach: float,
		height: float, own: StaticBody3D = null) -> float:
	var d := at - player.global_position
	if absf(d.y) > 0.34 or d.length_squared() > reach * reach:
		return INF
	var alignment := d.slide(Vector3.UP).normalized().dot(forward)
	if alignment < -0.15 and d.length() > 0.62:
		return INF
	var sight := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * height,
			at + Vector3.UP * height, player.collision_mask)
	sight.exclude = [player.get_rid(), own.get_rid()] if own else [player.get_rid()]
	if not player.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
		return INF
	return Focus.rank(d, forward)


# The boot can only reach a ball on roughly the same surface. Check the
# stance that the kick will use, including the lateral offset of the right foot.
func _can_kick(player: CharacterBody3D, pose: Pose, ball: Football, aim: Vector3) -> bool:
	var foot := Basis(Vector3.UP, atan2(aim.x, aim.z)) * KickPose.ball_position(pose)
	var move := ball.global_position - foot - player.global_position
	if absf(move.y) > 0.047:
		return false
	move.y = 0.0
	var hit := KinematicCollision3D.new()
	return not player.test_move(player.global_transform, move, hit) or hit.get_remainder().length() < 0.015
