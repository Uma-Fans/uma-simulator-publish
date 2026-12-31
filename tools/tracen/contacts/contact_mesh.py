"""Keep shared art intact while giving the exporter a smaller contact mesh."""

import bpy


def _display(art, label):
    group = bpy.data.node_groups.new(label, "GeometryNodeTree")
    for direction in ("INPUT", "OUTPUT"):
        group.interface.new_socket(
            name="Geometry", in_out=direction, socket_type="NodeSocketGeometry"
        )
    source = group.nodes.new("GeometryNodeObjectInfo")
    output = group.nodes.new("NodeGroupOutput")
    output.location.x = 240
    source.inputs["Object"].default_value = art
    group.links.new(source.outputs["Geometry"], output.inputs["Geometry"])
    return group


def install(objects, profile, label):
    """The exporter reads contacts before modifiers and art after evaluation.

    Keep the source unlinked so that there is no extra world placement. Insert
    Object Info *before* any bevel or custom normals, in object coordinates.
    """
    cache = {}
    for obj in objects:
        mesh = obj.data
        if mesh not in cache:
            name = mesh.name
            mesh.name = name + " • detail"
            art = bpy.data.objects.new(mesh.name, mesh)
            proxy = bpy.data.meshes.new(name)
            proxy["display_mesh"] = mesh
            points, faces, slots = [], [], []
            for face in profile(mesh):
                if isinstance(face, bpy.types.MeshPolygon):
                    slots.append(face.material_index)
                    coords = [mesh.vertices[i].co[:] for i in face.vertices]
                else:
                    slots.append(0)
                    coords = face
                faces.append(tuple(range(len(points), len(points) + len(coords))))
                points.extend(coords)
            assert faces, name
            proxy.from_pydata(points, [], faces)
            for mat in mesh.materials:
                proxy.materials.append(mat)
            for p, slot in zip(proxy.polygons, slots, strict=True):
                p.material_index = slot
            cache[mesh] = proxy, _display(art, label)
        obj.data, group = cache[mesh]
        mod = obj.modifiers.new(label, "NODES")
        mod.node_group = group
        obj.modifiers.move(len(obj.modifiers) - 1, 0)
