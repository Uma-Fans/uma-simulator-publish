"""Locate competing finishes on planar rectangular faces and set a small reveal.

The building kits consist mostly of closed, independent extrusions. Treat the
face of the backing piece as the adjustable surface. The rectangular pass moves only the
four corners of a solid with sufficient backing. The second survey clips
triangles on smaller returns and raked joints (see checks/queries/mitres.py).
Use world-space tests but do the work once on each shared local mesh.
"""

from collections import defaultdict

import bpy
import numpy as np


def values(items, field, width=1, dtype=np.int32):
    result = np.empty(len(items) * width, dtype)
    items.foreach_get(field, result)
    return result.reshape(-1, width) if width > 1 else result


def rectangles(mesh):
    faces = mesh.polygons
    ids = np.flatnonzero(
        (values(faces, "loop_total") == 4)
        & (values(faces, "area", dtype=np.float32) > 0.002)
    )
    loops = values(faces, "loop_start")[ids, None] + np.arange(4)
    vert = values(mesh.loops, "vertex_index")[loops]
    points = values(mesh.vertices, "co", 3, np.float32)[vert]
    # Only exact rectangular boxes aligned with the mesh axes. Do not edit
    # lettering, curves, bevel profiles, fabric, animated meshes or foliage.
    e = np.abs(np.roll(points, 1, axis=1) - points)
    valid = ((e > 0.000002).sum(2) == 1).all(1)
    ids = ids[valid]
    pts = points[valid]
    return (
        pts.min(1),
        pts.max(1),
        values(faces, "material_index")[ids],
        ids,
        values(faces, "normal", 3, np.float32)[ids],
    )


def planes(objects, different_only):
    definitions = {}
    material_id = {m: i for i, m in enumerate(bpy.data.materials)}
    result = []
    frames = {}
    for idx, obj in enumerate(objects):
        transform = np.array(obj.matrix_world)
        rotation = transform[:3, :3]
        axes = abs(rotation) > 0.00001
        frame = 0
        if not ((axes.sum(0) == 1).all() and (axes.sum(1) == 1).all()):
            # A rotated kit still has straight joints. Compare parallel kits
            # in their common horizontal frame, retaining real elevations.
            if different_only or not axes[2, 2] or axes[2, :2].any():
                continue
            angle = np.arctan2(rotation[1, 0], rotation[0, 0])
            angle = round(angle % (np.pi / 2), 6)
            frame = frames.setdefault(angle, len(frames) + 1)
            c, s = np.cos(angle), np.sin(angle)
            transform[:2] = np.array([[c, s], [-s, c]]) @ transform[:2]
            axes = abs(rotation) > 0.00001
        # Audit the pre-bevel joinery, including art behind a contact mesh.
        mesh = obj.data.get("display_mesh", obj.data)
        if mesh not in definitions:
            definitions[mesh] = rectangles(mesh)
        a, b, s, i, n = definitions[mesh]
        if not len(i):
            continue
        order = axes.argmax(1)
        scale = rotation[np.arange(3), order]
        A = a[:, order] * scale + transform[:3, 3]
        B = b[:, order] * scale + transform[:3, 3]
        lo, hi = np.minimum(A, B), np.maximum(A, B)
        normal = n[:, order] * np.sign(scale)
        j = np.arange(len(i))
        k = abs(normal).argmax(1)
        z = lo[j, k]
        d = np.sign(normal[j, k])
        u = (k + 1) % 3
        v = (k + 2) % 3
        # Ignore buried undersides at the terrain datum.
        keep = (z >= -0.00005) | (k != 2)
        keep &= (k != 2) | (d > 0) | (z > 0.03)
        ids = np.array([material_id[t.material] for t in obj.material_slots])
        result.append(
            np.column_stack(
                (
                    k + 3 * frame,
                    d,
                    z,
                    lo[j, u],
                    hi[j, u],
                    lo[j, v],
                    hi[j, v],
                    np.full(len(i), idx),
                    ids[s],
                    i,
                )
            )[keep]
        )
    return np.concatenate(result)


def overlaps(objects, *, different_only=False):
    data = planes(objects, different_only)
    if not len(data):
        return
    # Sort by plane and lower edge, with an active set on the short axis.
    key = (data[:, 0] * 2 + (data[:, 1] > 0)) * 100000000 + np.rint(data[:, 2] * 10000)
    order = np.lexsort((data[:, 3], key))
    for block in np.split(order, np.flatnonzero(np.diff(key[order])) + 1):
        if len(block) < 2:
            continue
        group = data[block]
        if different_only and group[:, 8].min() == group[:, 8].max():
            continue
        active = []
        for k, d, z, x, X, y, Y, o, t, i in group.tolist():
            active = [a for a in active if a[0] > x + 0.0001]
            for R, s, S, h, u, l in active:
                if (different_only and t == u) or S <= y or Y <= s:
                    continue
                gap = (min(Y, S) - max(y, s)) * (min(R, X) - x)
                if gap > 0.0006:
                    yield ((objects[int(o)], int(i)), (objects[int(h)], int(l)), gap)
            active.append((X, y, Y, o, t, i))


def eligible(mesh):
    # Require a third edge carrying the face into the depth of the solid.
    # A mitred or curved return may meet the cap obliquely.
    edges = values(mesh.edges, "vertices", 2)
    xyz = values(mesh.vertices, "co", 3, np.float32)
    degrees = np.bincount(edges.ravel(), minlength=len(xyz))
    sides = np.abs(xyz[edges[:, 0]] - xyz[edges[:, 1]])
    lengths = np.zeros_like(xyz)
    for column in [0, 1]:
        np.maximum.at(lengths, edges[:, column], sides)
    lengths[degrees != 3] = 0
    return lengths


def key_for(m, idx):
    face = m.polygons[idx]
    name = m.materials[face.material_index].name.lower()
    # Maintain trim, window glass and masonry over the cut ends of floor slabs.
    weight = 0
    if "plaster" in name or "roughcast" in name or "dado" in name or "wall •" in name:
        weight = -2
    elif "brick" in name or "porcelain" in name:
        weight = 1
    elif "glass" in name or "gilt" in name or "enamel" in name or "nickel" in name:
        weight = 2
    if "teaching floor" in m.name or "expansion joints" in m.name:
        weight -= 4
    return (weight, -face.area, m.name, idx)


def adjust():
    bpy.context.view_layer.update()
    objects = [
        o
        for o in bpy.context.scene.objects
        if o.type == "MESH" and not o.hide_render and not o.data.shape_keys
    ]
    pairs = set()
    for (a, i), (b, j), area in overlaps(objects, different_only=True):
        p = (a.data, i)
        q = (b.data, j)
        if p != q:
            pairs.add((p, q) if (a.data.name, i) < (b.data.name, j) else (q, p))
    result = recess(pairs)
    print("Material junctions", result, flush=True)
    same = dress_joints(objects, 0.00038)
    # A reveal can coincide with the back of an adjacent strip of trim.
    # Recompute contacts and use a smaller, distinct gauge for these.
    returns = dress_joints(objects, 0.00023)
    from checks.queries import mitres

    oblique = mitres.dress(objects)
    return {**result, "Stone and trim": same, "Returns": returns, "Architectural trim": oblique}


def dress_joints(objects, gauge):
    """Finish same-stone returns after the material hierarchy is established."""
    contacts = list(overlaps(objects))
    pairs = {((a.data, i), (b.data, j)) for (a, i), (b, j), _ in contacts}
    assert all(a != b for a, b in pairs), "Cut the shared return in its source profile"
    result = recess(pairs, gauge)
    print("Joinery", len(contacts), result, flush=True)
    return result


def recess(pairs, gauge=0.00068):
    # Graph colouring avoids creating another shared plane when three or more
    # materials meet at the same junction. Keep the prominent facing at zero.
    neighbours = defaultdict(set)
    for a, b in pairs:
        neighbours[a].add(b)
        neighbours[b].add(a)
    space = {}
    fixed = set()
    for mesh, idx in neighbours:
        if mesh not in space:
            space[mesh] = eligible(mesh)
        f = mesh.polygons[idx]
        axis = max(range(3), key=lambda k: abs(f.normal[k]))
        if min(space[mesh][j, axis] for j in f.vertices) < 0.0014:
            fixed.add((mesh, idx))
    offsets = {x: 0 for x in fixed}
    updates = defaultdict(dict)
    for target in sorted(
        neighbours.keys() - fixed, key=lambda a: key_for(*a), reverse=True
    ):
        used = {offsets[k] for k in neighbours[target] if k in offsets}
        slot = next(i for i in range(len(used) + 1) if i not in used)
        offsets[target] = slot
        if slot:
            mesh, idx = target
            face = mesh.polygons[idx]
            axis = max(range(3), key=lambda k: abs(face.normal[k]))
            distance = min(
                gauge * slot,
                0.0021,
                0.22 * min(space[mesh][j, axis] for j in face.vertices),
            )
            for j in face.vertices:
                updates[mesh][j, axis] = -face.normal[axis] * distance
    for mesh, delta in updates.items():
        for (j, k), value in delta.items():
            mesh.vertices[j].co[k] += value
        mesh.update()
    result = {
        "Pairs": len(pairs),
        "Recessed faces": sum(1 for v in offsets.values() if v),
        "Solids by mesh": len(updates),
    }
    return result


def check():
    """Audit the saved geometry, including the faces of linked returns."""
    shapes = [
        o
        for o in bpy.context.scene.objects
        if o.type == "MESH" and not o.hide_render and not o.data.shape_keys
    ]
    issues = sorted(
        (
            (round(area, 6), a.name, i, b.name, j)
            for (a, i), (b, j), area in overlaps(shapes)
        ),
        reverse=True,
    )
    print(f"{len(issues)} matching plane pairs above 6 cm²")
    for issue in issues[:20]:
        print(issue)
    if issues:
        raise AssertionError(f"Competing rectangular finishes at {len(issues)} joints")


if __name__ == "__main__":
    check()
