extends RefCounted

# Angles in model axes. Each link has its own angular velocity and inertia.
# Keep deformation relative to the authored shape, including pleats and hoops.
class Link:
	var name: StringName
	var root: StringName
	var drag: float
	var lag: float
	var friction: float
	var depth: int
	var front: bool
	var back: bool
	var side: float
	var angle := Vector2.ZERO
	var velocity := Vector2.ZERO
	var parent: Link
	var omega: float
	var gravity: float
	var rest: Vector2

	func _init(bone: StringName, length: float, stiffness: float) -> void:
		name = bone
		var section := name.get_slice("_", 3)
		front = section.begins_with("F")
		back = section.begins_with("B")
		side = 1.0 if "L" in section else (-1.0 if "R" in section else 0.0)
		depth = int(name.get_slice("_", 4))
		root = name.left(-2) + "00"
		lag = .6 * depth + .41 * side
		drag = .73 if back else (.0 if front else .53)
		if back and side == 0:
			drag *= .72
		gravity = 9.81 / clampf(length, 0.09, 0.38)
		omega = stiffness * (23.0 if depth == 0 else 16.5 / sqrt(float(depth)))
		friction = 2.0 * (.76 if depth == 0 else .56) * omega
		var hang := (0.035 if depth == 0 else 0.045) / maxf(1.0, depth)
		rest = Vector2(hang if front else (-hang if back else 0.0), -side * hang * 0.52)

	func advance(dt: float, target: Vector2) -> void:
		# Semi-implicit integration, with a gravity torque towards the hanging pose.
		var torque := (target - angle) * omega * omega - velocity * friction
		torque -= Vector2(sin(angle.x - rest.x), sin(angle.y - rest.y)) * gravity
		velocity = (velocity + torque * dt).limit_length(5.0)
		angle += velocity * dt


var _links: Array[Link] = []
var _dormant := true
var _time := 0.0
var _previous_speed := 0.0
var _previous_yaw := 0.0
var _gust := 0.0
var _cross := 0.0
var _model: Node3D
var _drag := 1.0


func _init(model: Node3D, rig: Skeleton3D, style: String) -> void:
	_model = model
	_previous_yaw = model.global_rotation.y
	var stiff := style in ["1028-40", "1030-40", "1028-01"]
	_drag = 0.76 if stiff else 1.0
	var by_id: Dictionary[int, Link] = {}
	for i in rig.get_bone_count():
		var name := rig.get_bone_name(i)
		if not name.begins_with("Sp_") or not "Skirt" in name or name.get_slice_count("_") != 5:
			continue
		var length := rig.get_bone_rest(i).origin.length()
		var link := Link.new(name, length, 1.15 if stiff else 1.0)
		link.parent = by_id.get(rig.get_bone_parent(i))
		by_id[i] = link
		_links.append(link)


func reset() -> void:
	_time = 0.0
	_previous_yaw = _model.global_rotation.y
	_previous_speed = 0.0
	_cross = 0.0
	_gust = 0.0
	for link in _links:
		link.angle = link.rest
		link.velocity = Vector2.ZERO


func step(delta: float, speed: float, phase: float, turns: Dictionary, weight: float) -> void:
	if _links.is_empty():
		return
	if weight <= .0001:
		if not _dormant:
			reset()
			_dormant = true
		return
	if _dormant:
		reset()
		_previous_speed = speed
		_dormant = false
	var yaw := _model.global_rotation.y
	var dt := clampf(delta, 0.0, 0.067)
	if dt > 0.0:
		_time += dt
		var acceleration := clampf((speed - _previous_speed) / dt, -22.0, 18.0)
		var rate := clampf(angle_difference(_previous_yaw, yaw) / dt, -5.0, 5.0)
		_gust = lerpf(_gust, acceleration * 0.005, 1.0 - exp(-14.0 * dt))
		_cross = lerpf(_cross, -rate * minf(speed, 6.0) * 0.004, 1.0 - exp(-9.0 * dt))
	else:
		reset()
	_previous_speed = speed
	_previous_yaw = yaw
	var pressure := speed * speed / (speed * speed + 21.0)
	var flow := clampf(pressure * 0.39 + _gust, -0.09, 0.39) * _drag
	var beat := phase * TAU
	var count := maxi(1, ceili(dt * 120.0))
	var sub_dt := dt / count
	var settle := 1.0 - smoothstep(.2, 2.0, speed)
	var limit := 1.0 - smoothstep(.0, 1.2, speed)
	for link in _links:
		# Native knee clearance, apron drape, support folds and wet panels
		# take precedence. Never apply a second rotation to an owned channel.
		if turns.has(link.name):
			link.velocity = Vector2.ZERO
			link.angle = link.rest
			continue
		var lower := link.depth > 0
		var lag := link.lag
		var eddy := 0.055 * sin(beat * 2.0 - lag) + 0.032 * sin(_time * 9.4 + lag * 2.0)
		var wave := pressure * eddy
		var goal := Vector2((flow + wave) * link.drag, _cross + wave * link.side * 0.52)
		if lower:
			if link.front:
				# A lifted thigh supports the upper panel. The loose hem still hangs down.
				var panel: Quaternion = turns.get(link.root, Quaternion.IDENTITY)
				var raised := maxf(0.0, -(panel * Vector3.UP).z)
				goal.x += raised * (0.18 if link.depth == 1 else 0.55) - 0.11 * pressure
				goal.x += wave * 0.6
			goal *= 0.68 / link.depth
			if link.parent:
				goal -= link.parent.velocity * 0.022
		else:
			goal.y *= 0.55
		goal += link.rest * settle
		for substep in count:
			link.advance(sub_dt, goal)
		var angles := link.angle * weight
		# Do not let airflow push the front into a raised knee.
		if link.front and not lower:
			angles.x = minf(angles.x, link.rest.x * limit)
		turns[link.name] = Quaternion.from_euler(Vector3(angles.x, 0.0, angles.y))
