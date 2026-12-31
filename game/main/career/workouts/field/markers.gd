## Temporary equipment on the existing campus. No collisions or extra viewport.
extends Node3D

const HOOP_HEIGHT := 1.04
const MINT := Color("39f6c8")
const GOLD := Color("ffbf4e")
const NAVY := Color("153354")
const WHITE := Color("f7fffb")
const GHOST := Color("aad6ec")
var _hoops: Dictionary[String,MeshInstance3D] = {}
var _materials: Dictionary[Color,StandardMaterial3D] = {}


func clear() -> void:
	_hoops.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _piece(geometry: PrimitiveMesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var shape := MeshInstance3D.new()
	shape.mesh = geometry
	if not _materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[tint] = mat
	shape.material_override = _materials[tint]
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.position = at
	add_child(shape)
	return shape


func bar(at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = dimensions
	return _piece(box, at, tint)


func ring(at: Vector3, radius: float, tint: Color, width := .052) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(.001, radius-width)
	torus.outer_radius = radius
	torus.rings = 56
	torus.ring_segments = 8
	return _piece(torus,at,tint)


func pin(at: Vector3, tint: Color, scale_m := .18) -> MeshInstance3D:
	var diamond := CylinderMesh.new()
	diamond.top_radius = scale_m
	diamond.bottom_radius = 0.0
	diamond.height = scale_m * 1.85
	diamond.radial_segments = 4
	return _piece(diamond,at,tint)


func post(at: Vector3, tint: Color, height := 1.25) -> void:
	bar(at + Vector3.UP * .045,Vector3(.34,.085,.34),NAVY)
	bar(at + Vector3.UP * (height*.5),Vector3(.079,height,.079),WHITE)
	bar(at + Vector3.UP * (height*.84),Vector3(.113,height*.32,.113),tint)


func gate(at: Vector3, radius: float, hurdle: bool, preview: bool) -> void:
	var tint := GHOST if preview else GOLD if hurdle else MINT
	for side: float in [-1.0,1.0]:
		var edge := at + Vector3.BACK * (radius * side)
		post(edge,tint,.58 if hurdle else 1.36)
		if not hurdle:
			bar(edge + Vector3(0,1.14,side*.22),Vector3(.035,.32,.45),tint)
	if hurdle:
		bar(at + Vector3.UP*.39,Vector3(.12,.13,2*radius),tint)
		for stripe in range(-4,5):
			bar(at + Vector3(-.065,.39,.48*stripe),Vector3(.02,.125,.18),NAVY)
		if not preview:
			bar(at + Vector3(-3.4,.027,0),Vector3(.19,.012,2*radius),GOLD)
	else:
		bar(at + Vector3.UP*.025,Vector3(.15,.014,2*radius),tint)


func buoys(at: Vector3, radius: float, preview: bool) -> void:
	var tint := GHOST if preview else MINT
	for side: float in [-1.0,1.0]:
		var edge := at + Vector3.RIGHT * (radius*side)
		var float_mesh := SphereMesh.new()
		float_mesh.radius = .17
		float_mesh.height = .34
		_piece(float_mesh,edge,tint)
		bar(edge + Vector3.UP*.25,Vector3(.045,.55,.045),WHITE)
		bar(edge + Vector3(side*.105,.47,0),Vector3(.22,.15,.04),tint)


func ride(at: Vector3, from: Vector3, radius: float, preview: bool, venue_id: String) -> void:
	var tint := GHOST if preview else MINT
	ring(at + Vector3.UP*.043,radius,tint,.083)
	var hoop := ring(at + Vector3.UP*HOOP_HEIGHT,radius,tint,.083)
	hoop.set_meta("venue_id",venue_id)
	_hoops[venue_id] = hoop
	var axis := (at-from).slide(Vector3.UP).normalized()
	hoop.quaternion = Quaternion(Vector3.UP,axis)
	for sign_: float in [-1.0,1.0]:
		post(at + Vector3.UP.cross(axis)*radius*sign_,tint,.88)


func gate_matches(mark: Dictionary, radius: float) -> bool:
	var hoop: MeshInstance3D = _hoops.get(mark.id)
	var expected := Vector3(mark.x,mark.y+HOOP_HEIGHT,mark.z)
	return is_instance_valid(hoop) and hoop.is_visible_in_tree() and hoop.get_meta("venue_id") == mark.id \
			and hoop.global_position.distance_to(expected) < .001 and absf(hoop.mesh.outer_radius-radius) < .001
