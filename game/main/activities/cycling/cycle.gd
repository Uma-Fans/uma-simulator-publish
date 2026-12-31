extends Node3D

const CycleGeometry := preload("res://game/main/activities/cycling/cycle_geometry.gd")
const CycleMesh := preload("res://game/main/activities/cycling/cycle_mesh.gd")
const Part := CycleMesh.Part

var layout: CycleMesh
var _parts: Dictionary[int, MeshInstance3D] = {}
var source: MeshInstance3D
var collider: StaticBody3D
var finish: String
var stationary: bool
var racked := true


func _ready() -> void:
	hide()


func parked_transform() -> Transform3D:
	# Trainers face the display. Only a racked bike turns towards the aisle.
	var yaw := PI if stationary else (-PI * 0.5 if racked else PI * 0.5)
	return source.global_transform.rotated_local(Vector3.UP, yaw)


func take() -> void:
	source.hide()
	if collider:
		collider.collision_layer = 0
	if _parts.is_empty():
		layout.prepare(source.mesh)
		for piece in layout.parts:
			_parts[piece] = _part(Part.keys()[piece], layout.parts[piece], layout.pivots[piece])
	ride(0, layout.rest_angle, 0.0)
	show()


func ride(distance: float, crank: float, fit: float) -> void:
	# Start from the exact orientation and proportions of this parked bike.
	var phase := lerp_angle(layout.rest_angle, crank, fit)
	var wheel := distance / CycleGeometry.RADIUS
	for piece in _parts:
		var node := _parts[piece]
		var target := Vector3.ZERO
		match piece:
			Part.FRONT:
				target = Vector3(0, 0.317, 0.455) if stationary else CycleGeometry.FRONT
				node.rotation.x = wheel
			Part.REAR:
				target = CycleGeometry.REAR
				node.rotation.x = wheel
			Part.CRANK:
				target = CycleGeometry.AXLE
				node.rotation.x = phase - layout.rest_angle
			Part.LEFT, Part.RIGHT:
				target = CycleGeometry.pedal(1.0 if piece == Part.LEFT else -1.0, phase) - Vector3.UP * CycleGeometry.PLATFORM
		node.position = layout.pivots[piece].lerp(target, fit)
		node.set_blend_shape_value(0, fit)


func park() -> void:
	hide()
	if stationary or (racked and global_position.distance_to(source.global_position) < 0.04):
		# Cancelling the first mount leaves the front wheel in its slot.
		global_transform = parked_transform()
	else:
		racked = false
		# The imported city and diamond frames point along their local +X.
		global_transform = global_transform.orthonormalized()
		source.global_transform = global_transform.rotated_local(Vector3.UP, -PI * 0.5)
	if collider:
		collider.global_transform = source.global_transform
		collider.collision_layer = 1
	source.show()


func _part(label: String, mesh: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.position = at
	add_child(part)
	return part
