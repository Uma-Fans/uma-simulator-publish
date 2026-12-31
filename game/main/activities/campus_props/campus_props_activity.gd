## One E owner. Keep sound and transient meshes on the physics timeline:
## rebinding a costume can sample the same pose twice.
extends "res://game/main/activities/player_activity.gd"

const Drawing := preload("res://game/main/activities/campus_props/drawing/drawing.gd")
const FountainWish := preload("res://game/main/activities/campus_props/fountain/fountain_wish.gd")
const Index := preload("res://game/main/activities/campus_props/campus_props_index.gd")
const Piano := preload("res://game/main/activities/campus_props/piano/piano.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const PropAudio := preload("res://game/main/activities/campus_props/prop_audio.gd")
const StandingPose := preload("res://game/main/activities/campus_props/performance.gd")

const ACTIONS := {
	"piano": "Play piano", "stage": "Rehearse", "chalk": "Write on board",
	"paint": "Paint", "wish": "Make a wish", "bell": "Ring bell",
}
const HINTS := {
	"approach": "Getting ready    •    E to cancel",
	"blocked": "Aisle blocked    •    E to cancel exit",
	"exit": "Finishing up",
	"piano": "Playing piano    •    E to stand",
	"stage": "Rehearsing    •    E to finish",
	"chalk": "Writing    •    E to finish",
	"paint": "Painting    •    E to finish",
	"wish": "Making a wish    •    E to finish",
	"bell": "Ringing the bell    •    E to finish",
}
const HINT_KEYS := {
	"piano": "campus.hint.prop_piano", "stage": "campus.hint.prop_stage",
	"chalk": "campus.hint.prop_chalk", "paint": "campus.hint.prop_paint",
	"wish": "campus.hint.prop_wish", "bell": "campus.hint.prop_bell",
}
const DURATION := {"bell": 1.18, "wish": 2.92}
const BLEND := .48

var spot := {}
var elapsed := .0
var weight := .0
var piano: Piano
var drawing := Drawing.new()
var _wish := FountainWish.new()
var _audio := PropAudio.new()
var _sounded := false
var _returning := false
var _origin: Vector3
var _yaw: float
var _arrival: float
var _last_step := .0
var _time := .0


func _init(player: CharacterBody3D, facing: Node3D, gait: Gait) -> void:
	super(Mode.CAMPUS_PROP, player, facing, gait)
	piano = Piano.new(player, facing, gait)


func start(place: Dictionary) -> void:
	spot = place
	_player.velocity = Vector3.ZERO
	_origin = _player.global_position
	_yaw = _facing.rotation.y
	_last_step = .0
	_arrival = .18 + _origin.distance_to(spot.stance) * .83
	match spot.kind:
		"piano": piano.start(spot)
		"paint", "chalk":
			drawing.start(_player, spot)
			# A hanging sleeve sweeps further forward than a raised hand.
			# Save the last part of the checked approach until it folds.
			if Drawing.covered(_gait.pose) and (spot.stance - _origin).dot(spot.forward) > 0:
				_last_step = .19 / maxf(.19, _origin.distance_to(spot.stance))
		"bell": spot.contact = Basis.looking_at(-spot.forward).inverse() * (spot.point - spot.stance)
		"stage":
			if spot.has("palm"):
				spot.contact = Basis.looking_at(-spot.forward).inverse() * (spot.palm - spot.stance)
		"wish": _wish.start(_player, spot.landing)


func hint(use_key := "E") -> String:
	if piano.waiting:
		return I18n.t("campus.hint.blocked", [use_key])
	if _returning:
		return I18n.t("campus.hint.prop_exit")
	if weight == 1.0:
		return I18n.t(HINT_KEYS[spot.kind], [use_key])
	return I18n.t("campus.hint.prop_approach", [use_key])


func release() -> void:
	if spot.kind == "piano":
		piano.release()
		_returning = piano.returning
	else:
		_returning = true
	if _returning:
		_audio.release()
	else:
		_sounded = false


func reset() -> void:
	if weight > .0 and spot.kind != "piano":
		_gait.update(.0, .0)
	_audio.reset()
	_wish.reset()
	drawing.reset()
	piano.reset()
	spot = {}
	_time = .0
	weight = .0
	elapsed = .0
	_returning = false
	_sounded = false


func tick(delta: float, _stick: Vector2, _direction: Vector3) -> bool:
	if not _returning and not Index.present(spot):
		release()
	if spot.kind == "piano":
		if not piano.tick(delta):
			reset()
			return false
		elapsed = piano.elapsed
		weight = 1.0 if elapsed >= .0 else .0
	else:
		if not _stand(delta):
			reset()
			return false
	if not _returning and not _sounded and weight == 1.0:
		var cue := .0
		match spot.kind:
			"bell": cue = StandingPose.TAP
			"wish": cue = FountainWish.IMPACT
		if elapsed >= cue:
			_audio.start(_player, spot.kind, elapsed, spot.get("letter", false))
			_sounded = true
	_audio.tick(delta)
	return true


# Stay on the checked approach. A closed sleeve needs room to unfold on
# release. Retrace only that short step and stop if the path is occupied.
func _stand(delta: float) -> bool:
	var before := _player.global_position
	if _returning:
		_time = maxf(_arrival, _time - delta) if _time >= _arrival else _time
	else:
		_time = minf(_time + delta, _arrival + BLEND)
	weight = smoothstep(_arrival, _arrival + BLEND, _time)
	if not _returning or (_last_step > 0 and _time >= _arrival):
		var walk := smoothstep(.0, _arrival, _time)
		var approach := walk * (1. - _last_step) + _last_step * smoothstep(.16, .94, weight)
		var next := _origin.lerp(spot.stance, approach)
		if not before.is_equal_approx(next) and _player.test_move(
				_player.global_transform.translated(Vector3.UP * .03), next - before):
			if not _returning:
				release()
				return false
			_last_step = 0.
		else:
			_player.global_position = next
		_facing.rotation.y = lerp_angle(_yaw, atan2(spot.forward.x, spot.forward.z), walk)
	if weight == 1.0 and not _returning:
		elapsed += delta
		if elapsed >= DURATION.get(spot.kind, INF):
			release()
	var speed := _player.global_position.distance_to(before) / delta
	_gait.update(delta, speed, _sample, weight)
	match spot.kind:
		"paint", "chalk": drawing.tick(elapsed, weight)
		"wish": _wish.tick(_gait.pose, elapsed, weight)
	return not _returning or weight > .0


func _sample(p: Pose) -> void:
	if spot.kind in ["paint", "chalk"]:
		drawing.sample(p, elapsed)
	else:
		var coin := _facing.to_local(_wish.point(elapsed)) if spot.kind == "wish" else Vector3.ZERO
		StandingPose.sample(p, spot, elapsed, coin)
