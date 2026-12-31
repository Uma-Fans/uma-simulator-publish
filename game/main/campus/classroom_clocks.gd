## Drive the hands on the shared classroom dial from tools/tracen/teaching/classwork.py.
## Split its triangles once, keeping the packed scene and collision unchanged.
extends RefCounted

const MeshLods := preload("res://game/main/campus/mesh_lods.gd")

const PIVOT := Vector3(0, 3.656, 0)
const PERIODS := [720., 60., 1.]
const ORIGINAL := [TAU * (10. + 8. / 60.) / 12., TAU * 8. / 60., TAU * 32. / 60.]
const HAND_NAMES := ["Hour", "Minute", "Second"]

var _hands := [[], [], []]


func install(campus: Node3D) -> void:
	var pieces: Array[ArrayMesh] = []
	for part in campus.get_children():
		if not part is MeshInstance3D or not part.mesh or not part.mesh.resource_name.ends_with("Classroom clock"):
			continue
		if pieces.is_empty():
			pieces = _split(part.mesh, campus.get_meta("material_names"))
			if pieces.is_empty():
				push_warning("Classroom clock geometry changed. Keeping the source dials.")
				return
		part.mesh = pieces[3]
		for i in 3:
			var hand := MeshInstance3D.new()
			hand.mesh = pieces[i]
			hand.name = HAND_NAMES[i]
			part.add_child(hand)
			_hands[i].append(hand)


func update(minutes: float) -> void:
	for i in 3:
		var turn := Basis(Vector3.RIGHT, TAU * fposmod(minutes, PERIODS[i]) / PERIODS[i] - ORIGINAL[i])
		var pose := Transform3D(turn, PIVOT - turn * PIVOT)
		for hand: MeshInstance3D in _hands[i]:
			hand.transform = pose


func _split(mesh: Mesh, names: PackedStringArray) -> Array[ArrayMesh]:
	if mesh.get_surface_count() != 1:
		return []
	var ink := names.find("Class • blue-black ink")
	var red := names.find("Class • wall clock hands")
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var groups: Array[PackedInt32Array] = [[], [], [], []]
	for start in range(0, indices.size(), 3):
		var vertex := indices[start]
		var row := roundi(uv[vertex].x)
		var group := 2 if row == red else 3
		if row == ink:
			# Numerals and ticks use the same ink. Match the two end rings
			# of each tapered rod, including its short counterweight.
			for i in 2:
				var axis := Vector3(0, cos(ORIGINAL[i]), sin(ORIGINAL[i]))
				var point := points[vertex] - PIVOT + Vector3.RIGHT * (.106 + i * .01)
				var width: float = [.009, .006][i]
				if point.distance_to(-axis * .031) <= width + .0001 or \
						point.distance_to(axis * [.135, .193][i]) <= width * .55 + .0001:
					group = i
					break
		groups[group].append_array(indices.slice(start, start + 3))
	var levels: Array = mesh.get("_surfaces")[0].get("lods", [])
	var lods := MeshLods.split(levels, points.size(), groups)
	var result: Array[ArrayMesh] = []
	for i in 4:
		# Each nine-sided rod has 18 side triangles and two seven-triangle caps.
		if i < 3 and groups[i].size() != 96:
			return []
		var piece := ArrayMesh.new()
		data[Mesh.ARRAY_INDEX] = groups[i]
		piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], lods[i])
		piece.surface_set_material(0, mesh.surface_get_material(0))
		result.append(piece)
	result[3].resource_name = mesh.resource_name
	return result
