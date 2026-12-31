"""Export the stair faces omitted from the broad campus collision meshes.

Keep the ordinary triangle order intact. Doors share several of these hosts
and the door index addresses individual triangles in the original collider.
"""

import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_campus import (
    axes,
    collision_faces,
    island_bounds,
    mesh_batches,
    read,
    write_array,
    write_json,
)

STEEL = "Athletics • Powder blue steel"
ENAMEL = "Athletics • Chalk white enamel"
SILVER = "Athletics • Stainless"
LEAD = "Athletics • Gunmetal"
WEST = ("Joinery • oiled oak", "Blackened brass")
THEATRE = "Theatre • upper circle and radial aisles"
GYM = "Gymnasium • locker runs, spectator gallery & entry"
POOL = "Natatorium • access and end walls"
COACH = "Entry   /   folded leaves, aisle divider and boarding steps"
TOWER = "Natatorium • two diving platforms and springboard"
REHEARSAL = "Rehearsal • stairs, room entrances & access galleries"
MATERIALS = {
    THEATRE: ("Athletics • Limestone", STEEL, LEAD),
    "Theatre • orchard terraces": (STEEL, ENAMEL, SILVER),
    "Terraces • central underpass, stairs and landings": (STEEL, ENAMEL),
    "Steel cantilever • roof, braces and viewing deck": (STEEL, ENAMEL),
    GYM: (STEEL, ENAMEL, LEAD, SILVER),
    POOL: (STEEL, SILVER),
    TOWER: (STEEL, ENAMEL),
    "Barrel hall • salmon façade, cornices & floor plates": (STEEL, ENAMEL),
    REHEARSAL: (STEEL, ENAMEL, SILVER),
    "Pavilion and stair": WEST,
    "Club porch": WEST,
    COACH: ("Class • satin nickel",),
}


def stair_faces(obj, label):
    mesh = obj.data
    if label in (REHEARSAL, TOWER):
        # These objects contain just the guards and the added landing.
        return np.ones(len(mesh.loop_triangles), dtype=bool)
    materials = [s.name in MATERIALS[label] for s in obj.material_slots]
    slots = read(mesh.polygons, "material_index")[
        read(mesh.loop_triangles, "polygon_index")
    ]
    extra = np.asarray(materials)[slots] & ~collision_faces(obj)
    if label == THEATRE:
        # Seven limestone aisles, each with 24 treads split into ten narrow
        # sectors. Include the curved perimeter rails, leave the seats alone.
        return extra

    # Select whole rods and posts, including their end caps. A sloping rail
    # is narrow along only one axis. Reject seat cushions, tread strips,
    # anchor plates and the large panels that share the same materials.
    low, high, islands = island_bounds(mesh)
    width, depth, height = (high - low).T
    thin, middle, length = np.sort(high - low, axis=1).T
    x, y, z = ((high + low) * 0.5).T
    rail = (thin >= 0.02) & (np.minimum(width, depth) < 0.1) & (length > 0.55)
    rail &= (middle < 0.1) | (height > 0.3)
    if label == GYM:
        rail &= (
            (abs(x) > 12.3)
            & (abs(x) < 15.1)
            & ((z > 3.4) | ((y < -14.85) & (abs(x) > 13.2)))
        )
    elif label == POOL:
        rail &= y < -22.9
    elif label == "Steel cantilever • roof, braces and viewing deck":
        rail &= (z > 3.2) & (z < 5.9) & (y > 195.8)
    elif label == "Pavilion and stair":
        rail &= abs(x) < 1.05
    elif label == "Club porch":
        rail &= (x > 0.3) & (x < 2.3)
    elif label == COACH:
        rail &= x > 4.1
    return extra & rail[islands]


def clear_coach_aisle(faces):
    # The upper returns bend into the aisle. Keep the section over the steps
    # beyond Y=.235 (aisle line) + .255 (capsule radius) + .05 clearance.
    limit = 0.54
    clipped = []
    for triangle in faces:
        polygon = []
        previous = triangle[-1]
        for vertex in triangle:
            if (previous[1] < limit) != (vertex[1] < limit):
                edge = vertex - previous
                polygon.append(previous + edge * ((limit - previous[1]) / edge[1]))
            if vertex[1] >= limit:
                polygon.append(vertex)
            previous = vertex
        for i in range(2, len(polygon)):
            clipped.append((polygon[0], polygon[i - 1], polygon[i]))
    return np.asarray(clipped, dtype=np.float32)


def write_display(out, materials, parts):
    """Pack a small display mesh with the installed campus material indices."""
    vertices, normals, finishes, indices = [], [], [], []
    for host, omit in parts:
        mesh = host.data
        names = [
            m.name if m.name in materials else m.name.split(".")[0]
            for m in mesh.materials
        ]
        slots = np.array([materials.index(name) for name in names])
        faces = read(mesh.loop_triangles, "polygon_index")
        ids = read(mesh.polygons, "material_index")[faces]
        rows = slots[ids]
        keep = np.array([name not in omit for name in names])[ids]
        corners = read(mesh.loop_triangles, "loops", 3)[keep, ::-1]
        used, remap = np.unique(corners.ravel(), return_inverse=True)
        uv = np.zeros((len(mesh.loops), 2), np.float32)
        uv[corners, 0] = rows[keep, None]
        indices.append(remap + sum(map(len, vertices)))
        points = read(mesh.vertices, "co", 3, np.float32)
        vertices.append(points[read(mesh.loops, "vertex_index")[used]])
        normals.append(read(mesh.corner_normals, "vector", 3, np.float32)[used])
        finishes.append(uv[used])
    write_array(out, axes(np.concatenate(vertices)))
    write_array(out, axes(np.concatenate(normals)))
    write_array(out, np.concatenate(finishes))
    write_array(out, np.concatenate(indices).astype(np.int32))


def write_replacements(out, scene, materials):
    # Capture the installed palette before the sports modules make local copies.
    sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tracen"))
    from sports.pool import diving_tower, tower_access
    from sports.rehearsal import stair_guards
    from sports.site import Part

    part = Part()
    stair_guards(part)
    guards = part.finish(scene.collection, "Rehearsal railing upgrade")
    # Preserve the installed treads, walls and door frames with their seam fixes.
    old_rails = (*MATERIALS[REHEARSAL], LEAD, "Athletics • Brushed brass")
    write_display(out, materials, [(scene.objects[REHEARSAL], old_rails), (guards, ())])

    # Keep the original broad collider for the tower, slabs and boards. The
    # game fits cylinders to the ladder. Only add the new landing and guards.
    part = Part()
    tower_access(part)
    landing = part.finish(scene.collection, "Diving platform access")
    part = Part()
    diving_tower(part, bpy.data.materials["Athletics • Springboard • enamel"])
    tower = part.finish(scene.collection, "Diving tower upgrade", bev=0.014)
    display = tower.evaluated_get(bpy.context.evaluated_depsgraph_get())
    write_display(out, materials, [(display, ())])
    return {REHEARSAL: guards, TOWER: landing}


def export(path):
    scene = bpy.context.scene
    scene.frame_set(1)
    batches = mesh_batches(scene, list(bpy.data.materials))
    with path.open("wb") as out:
        out.write(b"STR2")
        replacements = write_replacements(out, scene, list(bpy.data.materials.keys()))
        for (mesh, _, _), instances in batches.items():
            obj = instances[0]
            label = obj.name.split(".")[0]
            if label not in MATERIALS:
                continue
            if label in replacements:
                obj = replacements[label]
                mesh = obj.data
            extra = stair_faces(obj, label)
            triangles = read(mesh.loop_triangles, "vertices", 3)[extra, ::-1]
            faces = read(mesh.vertices, "co", 3, np.float32)[triangles]
            if label == COACH:
                faces = clear_coach_aisle(faces)
            write_json(out, [o.name for o in instances])
            write_array(out, axes(faces.reshape(-1, 3)))
            print(
                label,
                len(instances),
                "placements,",
                len(faces),
                "additional triangles",
            )


if __name__ == "__main__":
    export(Path(sys.argv[sys.argv.index("--") + 1]))
