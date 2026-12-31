## Local collision for guardrails, treads and the diving tower landing.
## Keep the broad collider intact for door indices.
extends Resource

const TOWER := preload("res://game/main/activities/climbing/diving_tower.gd").HOST
const REHEARSAL := "Rehearsal • stairs, room entrances & access galleries"

@export_storage var shapes: Dictionary[String, ConcavePolygonShape3D] = {}
@export_storage var replacements: Dictionary[String, ArrayMesh] = {}


func install(campus: Node) -> void:
	for host in campus.get_children():
		if not host is MeshInstance3D:
			continue
		var label: String = host.get_meta("source_name", "")
		if not shapes.has(label):
			continue
		if replacements.has(label):
			# Regional detail meshes still contain the original rails.
			host.material_override = host.mesh.surface_get_material(0)
			host.mesh = replacements[label]
			host.remove_meta("region_mesh")
		if Engine.is_editor_hint():
			continue
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		collider.shape = shapes[label]
		body.add_child(collider)
		host.add_child(body)
