## Movement controls, 49 frames per track. Baked by tools/walk/motion/bake_motion.py.
extends Resource

@export var WALK: Array[Vector3]
@export var RUN: Array[Vector3]
@export var FAST: Array[Vector3]
@export var POWER: Array[Vector3]
@export var ARM: Array[Vector3]
@export var BREATH: Array[Vector3]
@export var JUMP: Array[Vector3]
@export var CLIMB: Array[Vector3]
@export var STROKE: Array[Vector3]
@export var PEDAL: Array[Vector3]
@export var KICK: Array[Vector3]


func sample(track: Array, phase: float) -> Vector3:
	var frame := clampf(phase, 0.0, 1.0) * (track.size() - 1)
	var i := mini(floori(frame), track.size() - 2)
	return track[i].lerp(track[i + 1], frame - i)


func cycle(track: Array, step: float, closed := true) -> Vector3:
	var count := track.size() - int(closed)
	var frame := step * count
	var i := floori(frame) % count
	return track[i].cubic_interpolate(track[(i + 1) % count], track[posmod(i - 1, count)],
			track[(i + 2) % count], frame - floorf(frame))
