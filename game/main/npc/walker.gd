extends CharacterBody3D

const I18n := preload("res://game/main/i18n/i18n.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Ground := preload("res://game/main/player/ground.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Doors := preload("res://game/main/campus/doors/doors.gd")
const WALKER_LAYER := 1 << 3

# Both free roam and career only need these labels to draw the walker.
class Profile:
	var slug: String
	var name: String

	func _init(key: String, title: String) -> void:
		slug = key
		name = title


# WalkerModels owns the detached subtree until the same classmate returns.
class Parked:
	var body: Athlete
	var tag: Label3D

	func _init(model: Athlete, label: Label3D) -> void:
		body = model
		tag = label


var runner_id := 0
var activity: String
var tip_key: String
var tip: String:
	get: return I18n.t(tip_key) if tip_key else ""
var profile: Profile
var target := 1
var visits := 0
var stalls := 0
var visual: Athlete
var route: Array = []
var pace := 1.5
var pose_interval := 0.
var _pose_time := 0.
var _step := 1
var _rest := 0.0
var _wait := 0.0
var _ground := Ground.new()
var _stride := Gait.new()
var _doors: Doors
var _tag: Label3D
var _noticed := false
var _peer_wait := 0.0


func place(id: int, task: String, person: Profile, points: Array, doors: Doors, fraction: float,
		greeting := "") -> void:
	runner_id = id
	activity = task
	tip_key = greeting
	profile = person
	route = points
	_doors = doors
	name = "CampusRunner_%02d" % id
	# Walkers can meet at the same corner. Only they collide with one
	# another, so a stationary classmate can never block the player.
	collision_layer = WALKER_LAYER
	collision_mask = 1 | WALKER_LAYER
	floor_snap_length = 0.24
	floor_max_angle = 0.92
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.255
	capsule.height = 1.58
	shape.shape = capsule
	shape.position.y = 0.79
	add_child(shape)
	pace = 1.32 + (runner_id % 6) * 0.115
	if activity == "Sprint":
		pace = 3.4 + (runner_id % 5) * 0.26
	_start(fraction)


func _start(fraction: float) -> void:
	var length := 0.0
	for i in range(1,route.size()):
		length += route[i-1].distance_to(route[i])
	var offset := length * clampf(fraction,0.0,0.99)
	for i in range(1,route.size()):
		var span: float = route[i-1].distance_to(route[i])
		if offset <= span:
			position = route[i-1].lerp(route[i],offset/span) + Vector3.UP * 0.06
			target = i
			break
		offset -= span
	# Snap down to actual treads. If a partial map has no floor, keep the NPC in the roster only.
	var from := position + Vector3.UP*0.8
	var ground := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from,position - Vector3.UP*1.6,1))
	if ground.is_empty():
		route = []
		collision_layer = 0
		hide()
		return
	position.y = ground.position.y + 0.035
	if runner_id % 2 == 0 and fraction > 0.0:
		_step = -1
		target -= 1


func park() -> Parked:
	var cached := Parked.new(visual, _tag)
	remove_child(visual)
	_noticed = false
	visual = null
	_tag = null
	return cached


func detail(enabled: bool, prepared: Roster.SharedRig = null, cached: Parked = null) -> void:
	if enabled == is_instance_valid(visual):
		return
	if not enabled:
		_noticed = false
		visual.hide()
		visual.queue_free()
		visual = null
		_tag = null
		return
	# Re-entering view may put a previously distant walker beside the
	# camera. Sample the new rig immediately until the next LOD decision.
	pose_interval = 0.
	_pose_time = 0.
	visual = cached.body if cached else Athlete.new()
	add_child(visual)
	var direction: Vector3 = route[target] - position
	visual.rotation.y = atan2(direction.x, direction.z)
	if cached:
		_tag = cached.tag
		refresh_tag()
		visual.gait.reset()
		# Start a fresh heading sample, even after reversing on the route.
		visual.animate(0., 0.)
		return
	visual.build_visual(runner_id, profile.name, profile.slug, true, prepared)
	_tag = Label3D.new()
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.fixed_size = true
	_tag.pixel_size = 0.00072
	_tag.font = Style.font(900)
	_tag.font_size = 48
	_tag.position.y = 2.02
	_tag.outline_size = 11
	_tag.outline_modulate = Style.INK
	_tag.modulate = Style.WHITE
	_tag.visibility_range_end = 14.0 if tip_key.is_empty() else 8.0
	refresh_tag()
	visual.add_child(_tag)


func refresh_tag() -> void:
	if not _tag:
		return
	visual.title = profile.name
	_tag.text = profile.name
	if tip_key.is_empty() and activity != "Walk":
		var group := "action" if activity in ["Race", "Rest", "Train"] else "activity"
		_tag.text += "  /  " + I18n.term(group, activity)


func show_tag(enabled: bool) -> void:
	_tag.visible = enabled


func face_player(player: Vector3, delta: float) -> void:
	if visual:
		var direction := player - position
		# Commit both steps before the answer peaks.
		_turn_to(direction, delta * 1.39)
		_animate(delta, 0.0)


func _turn_to(direction: Vector3, delta: float) -> void:
	if not visual.gait:
		return
	var turn := visual.gait.turn
	if direction.slide(Vector3.UP).length_squared() > .04:
		turn.start(visual, atan2(direction.x, direction.z))
	turn.advance(visual, delta, true)


func _animate(delta: float, speed: float) -> void:
	_pose_time += delta
	# Stagger distant poses across physics ticks. Preserve elapsed stride
	# time when a turn brings the model back into the full-rate tier.
	if delta > 0. and pose_interval > delta and _pose_time < pose_interval:
		var period := maxi(1, roundi(pose_interval / delta))
		if (Engine.get_physics_frames() + runner_id) % period != 0:
			return
	visual.animate(_pose_time, speed)
	_pose_time = 0.0


# Hysteresis prevents another reaction at every step near four metres.
func can_notice(distance: float) -> bool:
	if distance > 5.3:
		_noticed = false
	return not _noticed and distance < 4.0 and visual and visual.gait \
			and visual.gait.gesture.kind in [Gait.Gesture.Kind.NONE, Gait.Gesture.Kind.PEER]


func notice(player: Node3D) -> void:
	_noticed = true
	visual.gait.gesture.notice(visual, player)


func can_greet_peer() -> bool:
	return _peer_wait <= 0.0 and visible and visual and visual.gait and pace < 2.3 \
			and _rest <= 0.0 and _wait < .08 and not visual.gait.turn.running \
			and visual.gait.gesture.kind == Gait.Gesture.Kind.NONE


func greet_peer(other: Node3D, reply: bool) -> void:
	_peer_wait = 7.5 + runner_id % 5
	visual.gait.gesture.notice(visual, other, true, reply)


func intended_velocity() -> Vector3:
	if _rest > 0.:
		return Vector3.ZERO
	return (route[target] - position).slide(Vector3.UP).normalized() * pace


func walk(delta: float, avoid := Vector3.ZERO) -> void:
	if route.is_empty():
		return
	_peer_wait = maxf(0, _peer_wait - delta)
	var goal: Vector3 = route[target]
	var travel := (goal-position).slide(Vector3.UP)
	var before := position
	# An occupied waypoint can be passed on either side, especially when
	# the player is standing at a route's turnaround point.
	if travel.length() < 0.13 or (travel.length() < .74 and avoid.length() > .4):
		visits += 1
		if target == 0 or target == route.size()-1:
			_step = -_step
			# Even the shortest stop leaves time to land the second step
			# and settle before starting down the return segment.
			_rest = 1.12 + runner_id % 4 * .55
		target += _step
		_wait = 0
		travel = (route[target] - position).slide(Vector3.UP)
	var speed := minf(pace,travel.length()/maxf(0.001,delta)) if _rest <= 0.0 else 0.0
	_rest -= delta
	# After passing someone, return to the clear centre of this segment
	# before the next door frame, even when the waypoint is far away.
	var segment: Vector3 = (route[target] - route[target - _step]).slide(Vector3.UP).normalized()
	var ahead := segment * maxf(0., travel.dot(segment) - 1.5)
	var motion := ((travel - ahead).normalized() + avoid).normalized() * speed
	if _doors:
		motion = _doors.assist(self, motion, delta)
	_ground.move(self,motion,delta,_stride,false)
	var displacement := (position-before).slide(Vector3.UP)
	if speed > 0.0 and displacement.length() < speed*delta*0.2:
		_wait += delta
		if _wait > 0.28 and _doors:
			var spot := _doors.nearby(position,travel.normalized())
			if spot and _doors.request_open(spot.node, self):
				if visual and visual.gait:
					_doors.reach(spot.node, visual, visual.gait.gesture, visual.gait.pose.size)
		if _wait > 2.0:
			stalls += 1
			_step = -_step
			target = clampi(target + _step,0,route.size()-1)
			if target == 0:
				_step = -1
			if target == route.size()-1:
				_step = 1
			_wait = 0
	else:
		_wait = 0
	if position.y < -3.0:
		route = []
		collision_layer = 0
		hide()
	if visual:
		if speed == 0.0:
			_turn_to(travel, delta)
		else:
			if visual.gait:
				visual.gait.turn.advance(visual, delta, false)
			if displacement.length() > 0.001:
				# A pull step travels backwards while the hand stays on the latch.
				var heading := travel if _doors and _doors.guiding(self) else displacement
				visual.rotation.y = rotate_toward(visual.rotation.y,atan2(heading.x,heading.z),delta*9.0)
		# Keep physics and heading at full rate. Distant rigs can take
		# larger animation steps without losing time on the stride clock.
		_animate(delta, displacement.length() / delta)
