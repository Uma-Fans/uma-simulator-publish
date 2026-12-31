## Leave the front tyre clear while Ground sweeps the rider capsule.
extends RefCounted

const Geometry := preload("res://game/main/activities/cycling/cycle_geometry.gd")
const Ground := preload("res://game/main/player/ground.gd")
const Pool := preload("res://game/main/activities/swimming/pool.gd")
const DECEL := 13.0
# Tab can refit the frame while stopped. Reserve the longest roster
# wheel reach (0.875 m × 1.141), plus 5 cm to turn clear of the wall.
const MIN_EXTENT := 1.05

var turn_blocked := false
var _player: CharacterBody3D
var _pool: Pool
var _ray := PhysicsRayQueryParameters3D.new()


func _init(player: CharacterBody3D, pool: Pool) -> void:
	_player = player
	_pool = pool
	_ray.exclude = [player.get_rid()]


func limit(speed: float, forward: Vector3, size: float, delta: float) -> float:
	# Include this tick's travel and leave room for the unscaled parked mesh.
	var extent := maxf(MIN_EXTENT, (Geometry.FRONT.z + Geometry.RADIUS) * size + .05)
	var span := speed * delta + speed * speed / (2.0 * DECEL)
	var origin := _player.global_position
	var room := _pool_room(origin, forward, span, extent)
	var space := _player.get_world_3d().direct_space_state
	_ray.collision_mask = _player.collision_mask
	var side := Vector3.UP.cross(forward) * .075 * size
	var hub := origin + Vector3.UP * Geometry.RADIUS * size
	for offset: Vector3 in [Vector3.ZERO, side, -side]:
		var distance := _barrier(space, hub + offset, forward, extent + span)
		room = minf(room, distance - extent)
	# Allow the tyre's shoulders to sweep out of a head-on stop, but
	# don't let a stationary steering input swing the wheel into a wall.
	turn_blocked = room < -.01
	if room >= span:
		return speed
	if room <= .001:
		return 0.0
	# Largest v with v*dt + v²/(2a) <= room. Also bounds a single tick
	# when a previously occluded obstacle suddenly comes into view.
	var step := DECEL * delta
	return minf(speed, sqrt(step * step + 2.0 * DECEL * room) - step)


func _barrier(space: PhysicsDirectSpaceState3D, hub: Vector3, forward: Vector3, length: float) -> float:
	_ray.from = hub
	_ray.to = hub + forward * length
	var hit := space.intersect_ray(_ray)
	if hit.is_empty():
		return INF
	var floor_y := cos(_player.floor_max_angle)
	if hit.normal.y >= floor_y:
		# The flat ray runs into an incline before it reaches the wall.
		# Follow the grade, still measuring stopping room horizontally.
		forward.y = -forward.dot(hit.normal) / hit.normal.y
		_ray.to = hub + forward * length
		hit = space.intersect_ray(_ray)
		if not hit or hit.normal.y >= floor_y:
			return INF
	var distance := hub.distance_to(Vector3(hit.position.x, hub.y, hit.position.z))
	if hit.collider.is_in_group("no_auto_step"):
		return distance
	# A kerb or the next few treads can reach hub height. Check for a
	# continuous upright face above the step before treating it as a wall.
	_ray.from = hub + Vector3.UP * Ground.MAX_RISE
	_ray.to = _ray.from + forward * (distance + .04)
	if space.intersect_ray(_ray):
		return distance
	var at := hub + forward * (distance + .01)
	_ray.from = at + Vector3.UP * Ground.MAX_RISE
	_ray.to = at - Vector3.UP * .12
	var top := space.intersect_ray(_ray)
	if top and top.normal.y >= floor_y:
		var rise: float = top.position.y - _player.global_position.y
		if rise <= Ground.MAX_RISE:
			return INF
		_ray.from -= forward * .09
		_ray.to -= forward * .09
		var tread := space.intersect_ray(_ray)
		if tread and tread.normal.y >= floor_y and top.position.y - tread.position.y <= Ground.MAX_RISE:
			return INF
	return distance


func _pool_room(origin: Vector3, forward: Vector3, span: float, extent: float) -> float:
	# Use Pool's own visibility and height rules. An endpoint-only check
	# misses diagonal approaches that enter and leave the same corner.
	if not _pool.inside(origin, extent + span):
		return span
	var start := _pool.basin.to_local(origin)
	var end := _pool.basin.to_local(origin + forward * span)
	var half := Pool.HALF + Vector3(extent, 1.0, extent)
	start.y = 0.0
	end.y = 0.0
	if absf(start.x) <= half.x and absf(start.z) <= half.z:
		# Changing rider size while stopped can enlarge the safety margin.
		var edge := 0 if absf(start.x) - half.x > absf(start.z) - half.z else 2
		return span if absf(end[edge]) > absf(start[edge]) else 0.0
	var entry = AABB(-half, half * 2.0).intersects_segment(start, end)
	return span if entry == null else start.distance_to(entry)
