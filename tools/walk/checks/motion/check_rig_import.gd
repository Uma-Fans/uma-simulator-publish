## Compare the worker's GLB arrays with the original bind-time mesh fit.
extends SceneTree

const Roster := preload("res://game/main/player/character_roster.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Profiles := preload("res://game/main/animation/baked/face_profiles.tres")
var vertices := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var checked := 0
	var peak := 0.
	for slug in Roster.discover():
		var rig := Roster.shared_rig(slug)
		if not rig or not Profiles.FIT.has(slug):
			continue
		var reference := Roster.instantiate(slug)
		if not reference:
			push_error("Could not load reference rig " + slug)
			quit(1)
			return
		root.add_child(reference)
		Gait.new().bind(reference, slug)
		var task := WorkerThreadPool.add_task(rig.decode)
		WorkerThreadPool.wait_for_task_completion(task)
		var prepared := Roster.instantiate_in_world(slug, rig)
		var error := INF
		if prepared and prepared.get_meta(&"fitted_eyes", "") == slug:
			error = _distance(reference, prepared)
		reference.free()
		if prepared:
			prepared.free()
		if not is_finite(error) or error > .00001:
			push_error("Rig import mismatch for %s, maximum difference %s mm" % [slug, error * 1000])
			quit(1)
			return
		peak = maxf(peak, error)
		checked += 1
	if checked:
		print("Rig import: ", checked, " models, ", vertices, " vertices, maximum difference ", peak * 1000, " mm")
	else:
		print("Rig import skipped. No calibrated external models.")
	quit()


func _distance(reference: Node3D, prepared: Node3D) -> float:
	var peak := 0.
	var parts := reference.find_children("*", "MeshInstance3D", true, false)
	if parts.is_empty() or parts.size() != prepared.find_children("*", "MeshInstance3D", true, false).size():
		return INF
	for part: MeshInstance3D in parts:
		var other := prepared.get_node_or_null(reference.get_path_to(part)) as MeshInstance3D
		if not other or part.mesh.get_surface_count() != other.mesh.get_surface_count():
			return INF
		for i in part.mesh.get_surface_count():
			var a: PackedVector3Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			var b: PackedVector3Array = other.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			if a.size() != b.size():
				return INF
			for j in a.size():
				peak = maxf(peak, a[j].distance_to(b[j]))
			vertices += a.size()
	return peak
