"""Measure actual intersection area of coplanar triangles on architectural trim."""

import re
from collections import defaultdict
from functools import lru_cache

import numpy as np

AREA = 2 / 10000  # square metres


def intersection(first, second):
    """Clip a CCW triangle against three oriented half planes, in plane coordinates."""
    polygon = first
    ax, ay = second[-1]
    for bx, by in second:
        clipped = []
        x, y = polygon[-1]
        d = (bx - ax) * (y - ay) - (by - ay) * (x - ax)
        for u, v in polygon:
            e = (bx - ax) * (v - ay) - (by - ay) * (u - ax)
            if (d < 0) != (e < 0):
                t = d / (d - e)
                clipped.append((x + t * (u - x), y + t * (v - y)))
            if e >= 0:
                clipped.append((u, v))
            x, y, d = u, v, e
        if len(clipped) < 3:
            return 0
        polygon = clipped
        ax, ay = bx, by
    return (
        abs(
            sum(
                x * v - y * u
                for (x, y), (u, v) in zip(polygon, polygon[1:] + polygon[:1])
            )
        )
        / 2
    )


SCOPE = re.compile(
    r"\b(eaves|lantern|stairwell|stairs?|switchbacks|flights|balusters?|rails?|railings|gutters?|cornices?|handrails?|parapets?|soffits?|pier|bay|fanlights)\b",
    re.IGNORECASE,
)


def read(items, field, width=1, dtype=np.int32):
    out = np.empty(len(items) * width, dtype)
    items.foreach_get(field, out)
    return out.reshape(-1, width) if width > 1 else out


def surfaces(mesh):
    triangles = mesh.loop_triangles
    mask = read(triangles, "area", dtype=np.float32) > AREA
    coords = read(mesh.vertices, "co", 3, np.float32).astype(float)
    return coords[read(triangles, "vertices", 3)[mask]], read(
        triangles, "polygon_index"
    )[mask]


def scan(objects):
    """Sweep co-oriented, pre-bevel triangles grouped by world-space plane.

    Count each triangle pair once. Ignore tessellation within one polygon
    and the same buried undersides as the rectangular campus survey.
    """
    definitions = {}
    data = []
    for j, obj in enumerate(objects):
        mesh = obj.data.get("display_mesh", obj.data)
        if mesh not in definitions:
            definitions[mesh] = surfaces(mesh)
        points, ids = definitions[mesh]
        matrix = np.array(obj.matrix_world)
        xyz = points @ matrix[:3, :3].T + matrix[:3, 3]
        data.append((xyz, ids, np.full(len(ids), j)))
    xyz, ids, obs = [np.concatenate(a) for a in zip(*data)]
    del data
    N = np.cross(xyz[:, 1] - xyz[:, 0], xyz[:, 2] - xyz[:, 0])
    N /= np.linalg.norm(N, axis=1)[:, None]
    d = np.einsum("ij,ij->i", N, xyz[:, 0])
    print("Architectural joints", len(objects), len(definitions), len(ids), flush=True)
    # Group same-facing planar facets. Project onto the dominant coordinate plane.
    axis = np.argmax(abs(N), 1)
    i = np.arange(len(ids))
    u, v = (axis + 1) % 3, (axis + 2) % 3
    x, y = xyz[i, :, u], xyz[i, :, v] * np.sign(N[i, axis])[:, None]
    lo, hi, bot, top = x.min(1), x.max(1), y.min(1), y.max(1)
    above = (N[:, 2] > -0.99999) | (xyz[:, :, 2].max(1) > 0.03)
    order = np.lexsort((lo, np.rint(d * 10000), *np.rint(N.T * 10000)))
    order = order[above[order]]
    keys = np.column_stack((N, d))
    groups = (
        np.flatnonzero(np.any(np.diff(np.rint(keys[order] * 10000), axis=0), axis=1))
        + 1
    )
    del keys
    for start, stop in zip(np.r_[0, groups], np.r_[groups, len(order)]):
        if stop - start < 2:
            continue
        block = order[start:stop]
        active = []
        bounds = zip(
            block,
            lo[block].tolist(),
            hi[block].tolist(),
            bot[block].tolist(),
            top[block].tolist(),
        )
        for a, left, right, low, high in bounds:
            active = [item for item in active if item[1] > left + 1e-5]
            for b, end, bottom, upper in active:
                if bottom >= high - 1e-5 or upper <= low + 1e-5:
                    continue
                if obs[a] == obs[b] and ids[a] == ids[b]:
                    continue
                if (min(right, end) - left) * (
                    min(high, upper) - max(low, bottom)
                ) < AREA * abs(N[a, axis[a]]):
                    continue
                if abs((xyz[b] - xyz[a, 0]) @ N[a]).max() > 0.00005:
                    continue
                area = intersection(
                    list(zip(x[a].tolist(), y[a].tolist())),
                    list(zip(x[b].tolist(), y[b].tolist())),
                ) / abs(N[a, axis[a]])
                if area > AREA:
                    yield (
                        objects[obs[a]],
                        int(ids[a]),
                        objects[obs[b]],
                        int(ids[b]),
                        area,
                    )
            active.append((a, right, low, high))


def _touching(points, ids, lo, hi, low, high):
    """Retain facets in the shared box. Measure area after the instance scale."""
    mask = ((lo <= high) & (hi >= low)).all(1)
    tri = points[mask]
    normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    size = np.linalg.norm(normal, axis=1)
    keep = (size > 2 * AREA) & (
        (normal[:, 2] > -0.99999 * size) | (tri[:, :, 2].max(1) > 0.03)
    )
    return tri[keep], ids[mask][keep], normal[keep] / size[keep, None]


def _crossings(a, b, left, right):
    """Test two distinct placements, including instances of the same mesh."""
    p, i, n = left
    q, j, m = right
    if not len(i) or not len(j):
        return
    if len(i) > len(j):
        yield from _crossings(b, a, right, left)
        return
    # Search a continuous normal interval. Quantising plane offsets in a
    # rotated block far from the world origin can separate matching faces.
    axis = np.argmax(m.std(0))
    order = np.argsort(m[:, axis])
    sorted_axis = m[order, axis]
    start = np.searchsorted(sorted_axis, n[:, axis] - 0.0001)
    stop = np.searchsorted(sorted_axis, n[:, axis] + 0.0001, side="right")
    for k in np.flatnonzero(start < stop):
        rows = order[start[k]:stop[k]]
        rows = rows[abs(m[rows] - n[k]).max(1) <= 0.0001]
        if not len(rows):
            continue
        close = abs((q[rows] - p[k, 0]) @ n[k]).max(1) <= 0.00005
        for r in rows[close]:
            if abs((p[k] - q[r, 0]) @ m[r]).max() > 0.00005:
                continue
            w = np.argmax(abs(n[k]))
            u, v = (w + 1) % 3, (w + 2) % 3
            if n[k, w] < 0:
                u, v = v, u
            area = intersection(p[k][:, [u, v]].tolist(), q[r][:, [u, v]].tolist()) / abs(n[k, w])
            if area > AREA:
                yield a, int(i[k]), b, int(j[r]), area


def cross_instances(objects):
    """Broad phase on all placements, then clip only neighbouring pairs.

    Bound memory by caching only a few blocks. The entire city contains
    millions of triangles after instancing, mostly separated by roads.
    """
    @lru_cache(maxsize=32)
    def definition(mesh):
        triangles = mesh.loop_triangles
        return (
            read(mesh.vertices, "co", 3, np.float32),
            read(triangles, "vertices", 3),
            read(triangles, "polygon_index"),
        )

    @lru_cache(maxsize=12)
    def placement(obj):
        points, triangles, ids = definition(obj.data.get("display_mesh", obj.data))
        # Small sloping faces lose precision in float32 several hundred
        # metres from the origin. Promote before applying the translation.
        matrix = np.asarray(obj.matrix_world, dtype=float)
        xyz = (points @ matrix[:3, :3].T + matrix[:3, 3])[triangles]
        return xyz, ids, xyz.min(1), xyz.max(1)

    matrices = np.array([o.matrix_world for o in objects], dtype=float)
    bounds = np.array([o.bound_box for o in objects], dtype=float)
    corners = bounds @ matrices[:, :3, :3].transpose(0, 2, 1) + matrices[:, None, :3, 3]
    lo, hi = corners.min(1), corners.max(1)
    pairs = 0
    for i, a in enumerate(objects):
        delta = np.minimum(hi[i], hi[:i]) - np.maximum(lo[i], lo[:i])
        for j in np.flatnonzero((delta >= -0.00005).all(1)):
            pairs += 1
            b = objects[j]
            low = np.maximum(lo[i], lo[j]) - 0.00005
            high = np.minimum(hi[i], hi[j]) + 0.00005
            yield from _crossings(
                a, b, _touching(*placement(a), low, high), _touching(*placement(b), low, high)
            )
    print("Across placements", len(objects), "objects,", pairs, "neighbouring pairs", flush=True)


def settle(hits, distance):
    # Use only one offset per local face, irrespective of how many
    # instances or tessellated triangles meet it.
    from junctions import key_for

    neighbours = defaultdict(set)
    for a, i, b, j, _ in hits:
        u, v = (a.data, i), (b.data, j)
        assert u != v, (a.name, b.name, i, "Cut the shared return at source")
        neighbours[u].add(v)
        neighbours[v].add(u)
    offsets = {}
    changes = defaultdict(dict)
    for target in sorted(neighbours, key=lambda f: key_for(*f), reverse=True):
        mesh, i = target
        used = {offsets[k] for k in neighbours[target] if k in offsets}
        slot = next(i for i in range(len(used) + 1) if i not in used)
        offsets[target] = slot
        if not slot:
            continue
        p = mesh.polygons[i]
        for v in p.vertices:
            # displace into solid, keeping common vertices shared
            changes[mesh].setdefault(v, []).append(-p.normal * (slot * distance))
    for mesh, edits in changes.items():
        for j, moves in edits.items():
            mesh.vertices[j].co += sum(moves[1:], moves[0])
        mesh.update()
    return {
        "Meshes": len(changes),
        "Recessed faces": sum(x > 0 for x in offsets.values()),
    }


def dress(objects):
    selected = [o for o in objects if SCOPE.search(o.name)]
    if not selected:
        return {}
    hits = list(scan(selected))
    result = settle(hits, 0.00031)
    print("Mitres", len(hits), result, flush=True)
    return result


def check():
    import bpy

    objects = [
        o
        for o in bpy.context.scene.objects
        if o.type == "MESH" and not o.hide_render and SCOPE.search(o.name)
    ]
    assert objects
    hits = list(scan(objects))
    print(f"{len(hits)} matching triangle pairs above 2 cm²")
    if hits:
        for a, i, b, j, area in sorted(hits, key=lambda h: -h[-1])[:12]:
            print(a.name, i, b.name, j, round(area * 10000, 2), "cm²")
        raise AssertionError(
            f"Competing architectural finishes at {len(hits)} triangles"
        )


if __name__ == "__main__":
    check()
