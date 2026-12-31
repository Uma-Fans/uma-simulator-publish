"""Index movable triangles in the same order as export_campus and pack_campus.

Run on the same saved Blender file. No geometry or animation is duplicated.
Each range is [first triangle, count] in one local surface or collider.
"""

import json
import sys
from collections import Counter
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from door_layout import layout, roof_inserts
from export_campus import (
    collision_faces,
    island_bounds,
    material_table,
    mesh_batches,
    read,
)


def ranges(mask):
    edges = np.flatnonzero(np.diff(np.r_[False, mask, False]))
    edges[1::2] -= edges[::2]
    return edges.tolist()


def owners(mesh, leaves):
    """Classify indivisible mesh islands so no bevels get left on the wall."""
    low, high, islands = island_bounds(mesh)
    labels = np.zeros(len(low), dtype=int)
    for i, leaf in enumerate(leaves, 1):
        bounds = leaf["bounds"]
        mask = np.ones(len(low), dtype=bool)
        if bounds:
            box = np.array(bounds).reshape((3, 2))
            mask = ((low >= box[:, 0] - 0.001) & (high <= box[:, 1] + 0.001)).all(axis=1)
        if "minimum_size" in leaf:
            mask &= ((high - low) >= leaf["minimum_size"]).all(axis=1)
            assert mask.sum() == 1, (mesh.name, leaf)
        assert mask.any() and not labels[mask].any(), (mesh.name, leaf)
        labels[mask] = i
    return labels[islands]


def export(path):
    scene = bpy.context.scene
    scene.frame_set(1)
    graph = bpy.context.evaluated_depsgraph_get()
    materials = list(bpy.data.materials)
    lut = material_table(materials)
    transparent = (lut[:, 3, 0] < 1) | (lut[:, 3, 1] > 0)
    batches = mesh_batches(scene, materials)
    records, occlusion = [], []
    counts = Counter()
    for (_, slots, _), objects in batches.items():
        first = objects[0]
        evaluated = first.evaluated_get(graph)
        mesh = evaluated.to_mesh() if first.type == "FONT" else evaluated.data
        faces = read(mesh.loop_triangles, "polygon_index")
        glass = transparent[np.array(slots)[read(mesh.polygons, "material_index")[faces]]]
        large = (read(mesh.loop_triangles, "area", dtype=np.float32) > 1.5) & ~glass
        groups = [(kind, list(parts)) for kind, parts in layout(first)]
        inserts = list(roof_inserts(first))
        if not groups and not inserts:
            occlusion.append(np.zeros(int(large.sum()) * len(objects), dtype=bool))
            if first.type == "FONT":
                evaluated.to_mesh_clear()
            continue
        leaves = [part for _, parts in groups for part in parts] + inserts
        draw = owners(mesh, leaves)
        occlusion.append(np.tile(draw[large] != 0, len(objects)))
        # Same pre-bevel polygon selection as export_campus.collision.
        raw = first.data
        collision = owners(raw, leaves)[collision_faces(first)]
        surfaces = [draw[mask] for mask in (~glass, glass) if mask.any()]
        for i, leaf in enumerate(leaves, 1):
            del leaf["bounds"]
            leaf.pop("minimum_size", None)
            leaf["faces"] = [ranges(s == i) for s in surfaces]
            leaf["physics"] = ranges(collision == i)
        for kind, parts in groups:
            counts[kind] += len(objects)
        records.append(
            {
                "names": [o.name for o in objects],
                "sizes": list(map(len, surfaces)),
                "physics": len(collision),
                "groups": groups,
                "inserts": inserts,
            }
        )
    mask = np.concatenate(occlusion)
    payload = {"hosts": records, "occluders": len(mask), "remove": ranges(mask)}
    path.write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(sum(counts.values()), counts, "occlusion", mask.sum(), len(mask))


if __name__ == "__main__":
    export(Path(sys.argv[sys.argv.index("--") + 1]))
