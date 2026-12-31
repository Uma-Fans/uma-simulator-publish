"""Export the complete evaluated daylight model to pack_campus.gd.

Retain every triangle in the base index buffer. Additional screen-space
LOD index buffers are independent from physics, doors and occlusion.
"""

import json
import struct
import sys
from collections import defaultdict
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))
from campus_materials import material_table
from export_reflections import export_reflections
from mesh_detail import write_surface

UP = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))


def read(items, field, width=1, dtype=np.int32):
    values = np.empty(len(items) * width, dtype)
    items.foreach_get(field, values)
    return values.reshape(-1, width) if width > 1 else values


def write_array(out, values):
    out.write(struct.pack("<I", values.nbytes))
    out.write(values.tobytes())


def write_json(out, data):
    write_array(
        out, np.frombuffer(json.dumps(data, ensure_ascii=False).encode(), np.uint8)
    )


def axes(points):
    return points[:, (0, 2, 1)] * np.array([1, 1, -1], np.float32)


def island_bounds(mesh):
    """Local bounds for each connected part and the part ID of every triangle."""
    points = read(mesh.vertices, "co", 3, np.float32)
    a, b = read(mesh.edges, "vertices", 2).T
    roots = np.arange(len(points))
    while True:
        u, v = roots[a], roots[b]
        if np.array_equal(u, v):
            break
        np.minimum.at(roots, np.maximum(u, v), np.minimum(u, v))
        roots = roots[roots]
    _, ids = np.unique(roots, return_inverse=True)
    low = np.full((ids.max() + 1, 3), np.inf)
    high = -low
    np.minimum.at(low, ids, points)
    np.maximum.at(high, ids, points)
    triangles = read(mesh.loop_triangles, "vertices", 3)
    return low, high, ids[triangles[:, 0]]


def collision(obj):
    # The walk capsule uses the broad original surfaces, before decorative bevels.
    collection = obj.users_collection[0].name
    if (
        obj.type == "FONT"
        or obj.name.startswith(("Zelkova", "Hedge •"))
        or collection.startswith("Three Goddesses")
        or collection in {"Residential streets", "Apartments and parks", "Summer hills"}
    ):
        return np.empty((0, 3), np.float32)
    mesh = obj.data
    points = axes(read(mesh.vertices, "co", 3, np.float32))
    triangles = read(mesh.loop_triangles, "vertices", 3)[:, ::-1]
    return points[triangles[collision_faces(obj)]]


def collision_faces(obj):
    mesh = obj.data
    areas = read(mesh.polygons, "area", dtype=np.float32)
    faces = read(mesh.loop_triangles, "polygon_index")
    # Each growth ring is a strip of small quads. Keep the actual cut,
    # including its inner wall and bottom, all the way down to the roots.
    if obj.name.startswith("Stump   /"):
        return np.ones(len(faces), dtype=bool)
    threshold = 0.04 if max(obj.dimensions) < 3 or "light" in obj.name.lower() else 0.15
    # The spring arm and the runner must both meet the stair guards.
    # A single face of the narrowest iron baluster is about 0.010 m².
    # For mixed-use meshes, export_stairs.py adds missing faces separately
    # to keep door triangle indices stable and decorative trim passable.
    if (
        obj.name.startswith(("Dogleg stair   /", "Return   /   teaching floors"))
        or "Maple floors, switchbacks" in obj.name
        or "Two flights   /   brass nosings" in obj.name
    ):
        threshold = 0.009
    solid = areas >= threshold
    # The pool deck, tiles and starting blocks share an object with the
    # water. Remove only liquid faces, leaving all other materials intact.
    water = [bool(slot.material.get("water_profile", 0)) for slot in obj.material_slots]
    if any(water):
        solid &= ~np.asarray(water)[read(mesh.polygons, "material_index")]
    return solid[faces]


def water_keys(objects):
    """Pack frame-relative XYZ offsets for the four sculpted water meshes.

    UV.y is the one-based index into a 2048-column frame. All other meshes
    keep zero there, including the shader-only pond and indoor pool.
    """
    index = {}
    width, frames = 2048, 36
    count = 0
    for obj in objects:
        if "Water cycle (frames)" in obj and obj.data not in index:
            index[obj.data] = count + 1
            count += len(obj.data.vertices)
    rows = max(1, (count + width - 1) // width)
    table = np.zeros((frames, rows * width, 4), np.float16)
    for mesh, offset in index.items():
        keys = mesh.shape_keys.key_blocks
        assert frames % len(keys) == 0
        base = read(keys[0].data, "co", 3, np.float32)
        region = table[:, offset - 1 : offset - 1 + len(base), :3]
        for i, k in enumerate(keys):
            delta = axes(read(k.data, "co", 3, np.float32) - base)
            assert np.isfinite(delta).all() and abs(delta).max() < 4
            region[i :: len(keys)] = delta
    print(f"Fountain animation: {len(index)} meshes, {count} points, {frames} frames")
    return table, index


def export_mesh(out, mesh, objects, slots, transparent, flow, lut):
    placements = [(UP @ o.matrix_world @ UP.transposed()).transposed() for o in objects]
    write_json(out, [o.name for o in objects])
    write_array(out, np.array(placements, np.float32)[:, :, :3])
    write_array(out, collision(objects[0]))

    points = axes(read(mesh.vertices, "co", 3, np.float32))
    normals = axes(read(mesh.corner_normals, "vector", 3, np.float32))
    loops = read(mesh.loop_triangles, "loops", 3)[
        :, ::-1
    ]  # Godot fronts are clockwise.
    vertices = read(mesh.loops, "vertex_index")
    faces = read(mesh.loop_triangles, "polygon_index")
    ids = np.array(slots, np.int32)[read(mesh.polygons, "material_index")[faces]]
    glass = transparent[ids]

    # Large opaque triangles are conservative occluders. Never close an opening
    # with a bounding box, nor include any transmissive surface in this set.
    area = read(mesh.loop_triangles, "area", dtype=np.float32)
    write_array(out, points[vertices[loops[(area > 1.5) & ~glass]]])
    for translucent in (False, True):
        mask = glass == translucent
        chosen = loops[mask]
        corners, indices = np.unique(chosen.ravel(), return_inverse=True)
        if len(corners) == 0:
            out.write(bytes(4))
            continue
        indices = indices.astype(np.int32).reshape(-1, 3)
        uv = np.zeros((len(corners), 2), np.float32)
        uv[indices, 0] = ids[mask, None]
        offset = flow.get(objects[0].data)
        if offset:
            assert len(mesh.vertices) == len(objects[0].data.vertices)
            uv[:, 1] = offset + vertices[corners]
        write_surface(out, objects[0].name, points[vertices[corners]], normals[corners], uv, indices, lut)


def daylight(scene):
    for obj in scene.objects:
        if obj.type != "LIGHT" or obj.hide_render or obj.data.energy <= 0:
            continue
        lamp = obj.data
        transform = UP @ obj.matrix_world
        yield {
            "kind": lamp.type,
            "power": lamp.energy,
            "color": list(lamp.color),
            "size": getattr(lamp, "size", 0.0),
            "angle": getattr(lamp, "angle", 0.0),
            "position": list(transform.translation),
            "direction": list(-transform.col[2].xyz),
        }


def mesh_batches(scene, materials):
    material_id = {m: index for index, m in enumerate(materials)}
    groups = defaultdict(list)
    for obj in scene.objects:
        if obj.hide_render or obj.type not in ("MESH", "FONT"):
            continue
        # Room color schemes include per-object overrides on shared geometry.
        slots = tuple(material_id[s.material] for s in obj.material_slots)
        mods = tuple(
            (m.type, getattr(m, "width", 0), getattr(m, "segments", 0))
            for m in obj.modifiers
        )
        groups[obj.data, slots, mods].append(obj)
    return groups


def export(path):
    scene = bpy.context.scene
    scene.frame_set(1)
    graph = bpy.context.evaluated_depsgraph_get()
    materials = list(bpy.data.materials)
    lut = material_table(materials)
    transparent = (lut[:, 3, 0] < 1) | (lut[:, 3, 1] > 0)
    groups = mesh_batches(scene, materials)
    placed = 0
    with open(path, "wb") as out:
        out.write(b"TAC5")
        write_json(out, [m.name for m in materials])
        write_array(out, lut)
        offsets, flow = water_keys(scene.objects)
        write_array(out, offsets)
        write_json(out, list(daylight(scene)))
        out.write(struct.pack("<I", len(groups)))
        for (_, slots, _), instances in groups.items():
            obj = instances[0].evaluated_get(graph)
            mesh = obj.to_mesh() if obj.type == "FONT" else obj.data
            export_mesh(out, mesh, instances, slots, transparent, flow, lut)
            placed += len(mesh.loop_triangles) * len(instances)
            if obj.type == "FONT":
                obj.to_mesh_clear()
    print(
        f"{len(groups)} batches, {sum(map(len, groups.values()))} placements, {placed:,} triangles"
    )


if __name__ == "__main__":
    target = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
    export(target)
    export_reflections(target.parent)
