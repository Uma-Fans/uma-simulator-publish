## Visual pacer on the neighbouring strip. The trainee's evidence and
## practice timer are independent of this actor.
extends RefCounted

const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Stride := preload("res://game/main/player/stride_speed.gd")

var speed := 0.0
var _actor: Athlete
var _lane: int
var _start: float
var _stopped := 0.0
var _turned := false
var _waved := false
var _returning := false


func _init(actor: Athlete, lane: int) -> void:
	_actor = actor
	_lane = lane
	_start = actor.position.x
	_ready_set()


func _ready_set() -> void:
	_actor.stage(1.0 if _lane == 1 else -1.0)
	_returning = false


func step(delta: float, running: bool, complete: bool, mark: float, runner: Vector3, pace: float) -> void:
	if running:
		if _actor.motion.waiting:
			_actor.motion.release(false)
		_actor.gait.turn.advance(_actor, delta, false)
		_actor.rotation.y = rotate_toward(_actor.rotation.y, PI * .5, 6.0 * delta)
		_returning = false
		# Match velocity first. Small position feedback rolls off at the
		# shared campus limit. No rubber-banding or position assignment.
		var stagger: float = [.54, -.76, .08][_lane]
		var gap := runner.x + stagger - _actor.position.x
		var target := clampf(pace + 2.4 * gap, 0.0, Stride.MAX_RUN_SPEED)
		# The push out of the blocks fades before the top end. Above
		# 18 m/s they use the same acceleration curve as the player.
		var boost := (5.6 - .38 * _lane) * (1.0 - smoothstep(11, 18, speed))
		var pull := Stride.pull(speed) + boost
		var rate := pull if target > speed else Stride.braking(speed)
		speed = move_toward(speed, target, rate * delta)
		_actor.position.x += speed * delta
	elif not _actor.motion.waiting:
		if speed > 0 and not _returning:
			speed = move_toward(speed, 0.0, Stride.braking(speed) * delta)
			_actor.position.x += speed * delta
		elif complete:
			_recover(delta, runner)
		else:
			_back_to_mark(delta, mark)
	_actor.animate(delta, speed, maxf(0.0, _actor.position.x - _start))


func _recover(delta: float, runner: Vector3) -> void:
	_stopped += delta
	var turn := _actor.gait.turn
	if not _turned and _stopped >= .14 + .04 * _lane:
		var toward := runner - _actor.position
		turn.start(_actor, atan2(toward.x, toward.z))
		_turned = true
	turn.advance(_actor, delta, true)
	if _turned and not turn.running and not _waved:
		_actor.gait.reaction.start(true, 0)
		_waved = true


func _back_to_mark(delta: float, mark: float) -> void:
	# An abandoned rep only resets to the saved split. Turn and jog
	# back in lane so the partner does not teleport through the player.
	_returning = true
	var dx := mark - _actor.position.x
	var close := absf(dx) < .04
	var heading := PI * .5 if close or dx > 0 else -PI * .5
	var turn := _actor.gait.turn
	if not turn.running and absf(angle_difference(_actor.rotation.y, heading)) > .18:
		turn.start(_actor, heading)
	turn.advance(_actor, delta, true)
	if turn.running or close:
		speed = 0.0
		if close and not turn.running:
			_start = mark
			_ready_set()
			_actor.motion.gather()
		return
	var target := minf(Stride.RUN_SPEED, sqrt(20 * absf(dx)))
	speed = move_toward(speed, target, 11.0 * delta)
	_actor.position.x = move_toward(_actor.position.x, mark, speed * delta)
