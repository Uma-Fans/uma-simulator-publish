## A case samples the installed player, using the runner's shared recorder and assertions.
extends RefCounted

const Record := preload("res://tools/walk/motion/record/activity_record.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Action := preload("res://game/main/activities/activity_controller.gd")
const Travel := preload("res://game/main/player/stride_speed.gd")
const Practice := preload("res://game/main/activities/practice.gd")
const DT := 1.0 / 60.0

var player: CharacterBody3D
var record: Record
var gait: Gait
var action: Action
var subset: PackedStringArray
var export_detail: bool
var _verify: Callable


func _init(body: CharacterBody3D, take: Record, clips: PackedStringArray, detail: bool, verify: Callable) -> void:
	player = body
	gait = player.gait
	action = player.activity
	record = take
	subset = clips
	export_detail = detail
	_verify = verify


func _check(ok: bool, label: String) -> void:
	_verify.call(ok, label)


func _begin(clip: String, point := Vector3.ZERO, heading := Vector3.BACK) -> bool:
	if not subset.is_empty() and not subset.has(clip):
		return false
	player.reset_position()
	player.position = point
	player.facing.rotation.y = atan2(heading.x, heading.z)
	record.begin(clip)
	return true


func _ground(motion: Vector3, powered := false) -> void:
	var before: Vector3 = player.position
	player.ground.move(player, motion, DT, gait, true, powered)
	var travel: Vector3 = player.position - before
	player.ground.animate(gait, DT, travel.slide(Vector3.UP).length() / DT, player.velocity.y,
			0, travel.y / DT, action.pool.rail_room())


func _sole(bone: String, forward: float) -> Vector3:
	var offset := Vector3(0, -gait.pose.rest[bone].y, forward * gait.pose.size)
	return player.facing.global_transform * _marker(bone, offset)


func _marker(bone: StringName, offset := Vector3.ZERO) -> Vector3:
	var rig := gait.pose.rig
	var frame: Transform3D = player.model.global_transform.affine_inverse() * rig.global_transform
	var j := rig.find_bone(bone)
	var rest := frame * rig.get_bone_global_rest(j)
	return frame * rig.get_bone_global_pose(j) * (rest.basis.inverse() * offset)
