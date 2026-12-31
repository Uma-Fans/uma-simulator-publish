## One activity controls the capsule and gait until its last physics tick.
## Each concrete activity owns its entry checks and its own transition phases.
@abstract
extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const Gait := preload("res://game/main/animation/gait.gd")

enum Mode { GROUND, BIKE, WALL, KICK, FURNITURE, SWIM, CAMPUS_PROP, LADDER }

var mode: Mode
var _player: CharacterBody3D
var _facing: Node3D
var _gait: Gait


func _init(kind: Mode, player: CharacterBody3D, facing: Node3D, gait: Gait) -> void:
	mode = kind
	_player = player
	_facing = facing
	_gait = gait


## Return true while the activity still owns movement. Climbing uses the raw
## stick, while swimming and riding use the camera-relative world direction.
@abstract func tick(delta: float, stick: Vector2, direction: Vector3) -> bool

## Release may take several ticks or wait for a safe exit. Reset is immediate.
@abstract func release() -> void
@abstract func reset() -> void
@abstract func hint(use_key := "E") -> String
