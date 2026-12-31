## Selects a campus target and delegates movement to one activity at a time.
extends RefCounted

signal track_selected

const CampusPropsActivity := preload("res://game/main/activities/campus_props/campus_props_activity.gd")
const CampusPropsIndex := preload("res://game/main/activities/campus_props/campus_props_index.gd")
const I18n := preload("res://game/main/i18n/i18n.gd")
const DivingLadder := preload("res://game/main/activities/climbing/diving_ladder.gd")
const Doors := preload("res://game/main/campus/doors/doors.gd")
const EquipmentIndex := preload("res://game/main/activities/equipment_index.gd")
const Focus := preload("res://game/main/activities/activity_focus.gd")
const FurnitureActivity := preload("res://game/main/activities/furniture/furniture_activity.gd")
const FurnitureIndex := preload("res://game/main/activities/furniture/furniture_index.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Ground := preload("res://game/main/player/ground.gd")
const Kicking := preload("res://game/main/activities/football/kicking.gd")
const PlayerActivity := preload("res://game/main/activities/player_activity.gd")
const Pool := preload("res://game/main/activities/swimming/pool.gd")
const Practice := preload("res://game/main/activities/practice.gd")
const Riding := preload("res://game/main/activities/cycling/riding.gd")
const Wall := preload("res://game/main/activities/climbing/wall.gd")

enum Command { NONE, USE, CLIMB }
const Mode := PlayerActivity.Mode

# This exact target drives both the marker and E. An individual spot on a
# shared mesh (a bench, shelf or room) has its own slot within the host.
var target := {}
var _focus := Focus.new()
var practice: Practice
var doors: Doors
var mode: PlayerActivity.Mode:
	get: return _current.mode if _current else Mode.GROUND
var equipment_index := EquipmentIndex.new()
var furniture_index := FurnitureIndex.new()
var props_index := CampusPropsIndex.new()
var props: CampusPropsActivity
var ladder: DivingLadder
var wall: Wall
var riding: Riding
var furniture: FurnitureActivity
var pool: Pool
var kicking: Kicking
var _current: PlayerActivity
var _player: CharacterBody3D
var _facing: Node3D
var _gait: Gait


func _init(player: CharacterBody3D, facing: Node3D, gait: Gait, ground: Ground) -> void:
	_player = player
	_facing = facing
	_gait = gait
	wall = Wall.new(player, facing, gait)
	ladder = DivingLadder.new(player, facing, gait)
	kicking = Kicking.new(player, facing, gait)
	furniture = FurnitureActivity.new(player, facing, gait)
	props = CampusPropsActivity.new(player, facing, gait)
	pool = Pool.new(player, facing, gait)
	riding = Riding.new(player, facing, gait, ground, pool)


func bind(campus: Node3D, campus_doors: Doors, track: Practice) -> void:
	doors = campus_doors
	practice = track
	furniture_index.bind(campus)
	props_index.bind(campus)
	pool.bind(campus)
	ladder.tower.bind(campus)
	equipment_index.bind(campus)
	furniture.bind()


func reset() -> void:
	if _current:
		_current.reset()
		_current = null
	target = {}
	_focus.reset()
	furniture_index.clear_previews()


func nearby(only := {}, preview := false) -> Dictionary:
	if mode != Mode.GROUND or not _player.is_on_floor():
		return {}
	if only and not is_instance_valid(only.get("node")):
		return {}
	var kind: String = only.get("kind", "")
	var at := _player.global_position
	var forward := _facing.global_basis.z
	var best := {}
	if practice and kind in ["", "track"]:
		best = _prefer(best, practice.nearby(at))
	if kind in ["", "bike", "kick"]:
		best = _prefer(best, equipment_index.nearest(_player, forward, _gait.pose,
				kicking.practice_ball, kicking.practice_aim, only.get("node")))
	if kind in ["", "ladder"]:
		best = _prefer(best, ladder.nearby())
	if kind in ["", "swim"]:
		best = _prefer(best, pool.nearby())
	if kind in ["", "sit", "read", "eat", "rest"]:
		best = _prefer(best, furniture_index.nearest(_player, forward, only.get("slot", -1), preview))
	if doors and kind in ["", "door"]:
		best = _prefer(best, doors.nearby(at, forward, only.get("node")))
	# Only keys and canvases may compete with nearby seats. Turning back
	# towards the bench or stool restores the original sitting prompt.
	if (kind.is_empty() or CampusPropsActivity.ACTIONS.has(kind)) and (not best or best.kind == "sit"):
		var prop := props_index.nearest(_player, forward, only.get("slot", -1))
		if not best or (prop.get("kind") == "piano" and prop.host == best.node) \
				or (prop.get("kind") == "paint" and forward.dot(prop.forward) > .85):
			best = _prefer(best, prop)
	# Walls are background surfaces. C checks for the ladder first,
	# then for a wall even when another object has the E prompt.
	if not best and kind in ["", "wall"]:
		best = _prefer(best, wall.nearby())
	if best:
		best.action = _action(best)
	return best


func _prefer(best: Dictionary, spot: Dictionary) -> Dictionary:
	if not spot:
		return best
	if not spot.has("score"):
		var marker: Vector3 = spot.get("marker", spot.point)
		spot.score = Focus.rank(marker - _player.global_position, _facing.global_basis.z)
	return spot if not best or spot.score < best.score else best


static func _action(spot: Dictionary) -> String:
	if spot.kind == "ladder":
		return DivingLadder.ACTIONS[spot.slot]
	if spot.kind == "door":
		return "close" if spot.node.want_open else "open"
	return "pedal" if spot.get("stationary", false) else spot.kind


func prompt() -> String:
	if target.is_empty():
		return ""
	if target.kind == "door":
		if not is_instance_valid(target.node):
			return ""
		if target.node.blocked:
			if target.node.assisting():
				return I18n.t("campus.action.moving")
			return I18n.t("campus.action.back" if target.node.want_open else "campus.action.aside")
	return I18n.t("campus.action." + target.action)


func _confirmed(preview := false) -> Dictionary:
	# Do not silently switch to the next chair or an adjacent book if
	# something moved between drawing the prompt and handling the key.
	if not target:
		return {}
	var spot := nearby(target, preview)
	return spot if Focus.same(target, spot) else {}


## Only ground movement can start an activity. Recheck the displayed
## target here so callers cannot select a different object by accident.
func request(command: Command) -> void:
	if command == Command.NONE:
		return
	if _current:
		_current.release()
		return
	if not _player.is_on_floor():
		return
	# Only a live sweep of the displayed slot may supply an interaction path.
	furniture_index.clear_previews()
	var spot := ladder.nearby() if command == Command.CLIMB else _confirmed()
	if not spot and command == Command.CLIMB:
		spot = {"kind": "wall"}
	match spot.get("kind"):
		"track": track_selected.emit()
		"door": doors.operate(spot.node, _facing, _gait.gesture, _gait.pose.size)
		"bike":
			if riding.start(spot):
				_current = riding
		"ladder":
			ladder.start(spot)
			_current = ladder
		"wall":
			if wall.start():
				_current = wall
		"kick":
			kicking.start(spot)
			_current = kicking
		"swim": enter_water(true)
		"read", "eat", "rest", "sit":
			furniture.start(spot)
			_current = furniture
		var kind when CampusPropsActivity.ACTIONS.has(kind):
			props.start(spot)
			_current = props


func enter_water(dive := false) -> void:
	pool.enter(dive)
	_current = pool


func tick(delta: float, stick: Vector2, direction: Vector3) -> void:
	if _current and not _current.tick(delta, stick, direction):
		_current = null


func refresh_target(delta := 1.0 / 60.0) -> void:
	furniture_index.begin_preview()
	var best := nearby({}, true)
	var current := best if Focus.same(best, target) else _confirmed(true)
	# The wall is offered only when there is no object to interact with.
	if current.get("kind") == "wall" and best.get("kind") != "wall":
		current = {}
	if CampusPropsActivity.ACTIONS.has(current.get("kind")) and best.get("kind") in [
			"door", "track", "swim", "bike", "kick", "read", "eat", "rest"]:
		current = {}
	target = _focus.select(current, best, delta)


func hint(use_key := "E") -> String:
	return _current.hint(use_key) if _current else ""
