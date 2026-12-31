"""Independent frame-one inventory of the original Blender scene for check_campus.gd."""

import json
import sys
from collections import Counter
from pathlib import Path

import bpy
import numpy as np


def axes(v):
    return [v.x, v.z, -v.y]


def placement(matrix):
    # Transform columns in Godot's X (east), Y (up), Z (south) coordinate system.
    return [axes(matrix.col[0]), axes(matrix.col[2]), axes(-matrix.col[1]), axes(matrix.translation)]


def histogram(obj, slots):
    mesh = obj.to_mesh()
    try:
        triangles = np.empty(len(mesh.loop_triangles), dtype=np.int32)
        mesh.loop_triangles.foreach_get("material_index", triangles)
        counts = Counter()
        for slot, count in enumerate(np.bincount(triangles)):
            if count:
                counts[slots[slot]] += int(count)
        return {"triangles": len(triangles), "materials": counts}
    finally:
        obj.to_mesh_clear()


def inventory(scene):
    scene.frame_set(1)
    graph = bpy.context.evaluated_depsgraph_get()
    ids = {m: i for i, m in enumerate(bpy.data.materials)}
    cache, records = {}, {}
    for obj in scene.objects:
        if obj.type not in {"MESH", "FONT"} or obj.hide_render:
            continue
        evaluated = obj.evaluated_get(graph)
        slots = tuple(ids[slot.material] for slot in obj.material_slots)
        key = obj.data, slots
        if key not in cache:
            cache[key] = histogram(evaluated, slots)
        records[obj.name] = {"pose": placement(evaluated.matrix_world), **cache[key]}
    total = sum(record["triangles"] for record in records.values())
    print(f"{len(records):,} placements, {len(cache):,} mesh and material combinations, {total:,} triangles")
    return records


destination = Path(sys.argv[sys.argv.index("--") + 1])
destination.write_text(json.dumps(inventory(bpy.context.scene), ensure_ascii=False), encoding="utf-8")
