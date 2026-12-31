## Resolve model-space landmarks once. Only the mesh names and authored axes
## are part of the contract with the campus packer. Distances are in metres.
extends RefCounted


static func bell(host: MeshInstance3D, counter: MeshInstance3D) -> Dictionary:
	var brass := host.get_aabb()
	var top := brass.get_center()
	top.y = brass.end.y
	var point := host.to_global(top)
	var desk := counter.get_aabb()
	var edge := counter.to_local(point)
	if not desk.grow(brass.size.y + .02).has_point(edge):
		return {}
	edge.z = desk.end.z
	edge.y = desk.position.y
	var forward := -counter.global_basis.z.normalized()
	# The button is under the right hand. Leave the capsule outside the lip.
	var stance := counter.to_global(edge) - forward * .286 + Vector3.UP.cross(forward) * .106
	return {"node": host, "kind": "bell", "point": point, "forward": forward,
			"floor": stance.y, "stance": stance, "support": counter}


static func microphone(host: MeshInstance3D, lectern: bool) -> Dictionary:
	# The theatre lamps and mic share one mesh, with its pivot at the map
	# origin. The windscreen crown is above every other vertex in either mesh.
	var crown := Vector3(0, -INF, 0)
	for i in host.mesh.get_surface_count():
		for v: Vector3 in host.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if v.y > crown.y:
				crown = v
	var box := host.get_aabb()
	var point := host.to_global(crown)
	var forward := (host.global_basis.z if lectern else host.global_basis.x).normalized()
	var base := crown
	if lectern:
		base = box.get_center()
		base.z = box.position.z
	base.y = box.position.y
	var stance := host.to_global(base) - forward * (.317 if lectern else .373)
	var spot := {"node": host, "kind": "stage", "point": point, "forward": forward,
			"stance": stance, "floor": stance.y, "lectern": lectern}
	if lectern:
		# Find the broad top face, ignoring the microphone and gooseneck.
		var faces := host.mesh.get_faces()
		var desk := AABB()
		for i in range(0, faces.size(), 3):
			var a := faces[i]
			var b := faces[i + 1]
			var c := faces[i + 2]
			if absf((b - a).cross(c - a).y) < .12 or a.y <= desk.end.y:
				continue
			desk = AABB(a, Vector3.ZERO).expand(b).expand(c)
		if desk.size.x > .25:
			var rest := desk.get_center()
			rest.x += desk.size.x * .31
			rest.z = desk.position.z + .022
			spot.palm = host.to_global(rest)
	return spot


static func rim(host: MeshInstance3D, water: MeshInstance3D) -> Array[Dictionary]:
	var stone := host.get_aabb()
	var pool := water.get_aabb()
	var result: Array[Dictionary] = []
	# Match the 32 individual segments in the coping. The landing is inside
	# the water disk, never on the outer stones or the raised inner basin.
	for i in 32:
		var radial := Vector3.BACK.rotated(Vector3.UP, i * TAU / 32)
		var edge := stone.get_center() + radial * stone.size * .5
		edge.y = stone.position.y
		var forward := -(host.global_basis * radial).normalized()
		var stance := host.to_global(edge) - forward * .43
		var point := water.to_global(pool.get_center() + radial * pool.size * .5)
		point.y = water.to_global(pool.position).y + .012
		result.append({"node": host, "kind": "wish", "support": water, "point": point,
				"marker": host.to_global(edge) + Vector3.UP * stone.size.y * .54,
				"forward": forward, "floor": stance.y, "stance": stance,
				"landing": point + forward * .68})
	return result
