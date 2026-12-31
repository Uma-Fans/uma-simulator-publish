"""Contacts within the repeated bedroom kits, including their independent plinths."""

from collections import Counter
from itertools import product

from mathutils.bvhtree import BVHTree

ROOMS = {
    "Single   /   Botany": 160,
    "Single   /   Art": 160,
    "Twin   /   gallery rooms": 88,
    "Twin   /   entrance storage": 8,
    "Nightstands, mini fridge": 8,
}


def beds(tag):
    if tag.startswith("Single"):
        s = 1 if tag.endswith("Botany") else -1
        yield 1.603 * s, 1.546, -1.378 * s, 1.462
    elif tag == "Twin   /   gallery rooms":
        for side in (-1, 1):
            yield 1.681 * side, 1.495, 1.284 * side, 3.335


def plinths(tag):
    """Centres, four probe offsets, and the recessed panel's nominal top."""
    if tag.startswith("Single"):
        s = 1 if tag.endswith("Botany") else -1
        yield "wardrobe", -1.566 * s, 3.802, 0.7, 0.22, 0.076
        yield "dresser", 1.591 * s, 3.817, 0.55, 0.2, 0.058
        yield "nightstand", 0.214 * s, 0.541, 0.25, 0.15, 0.046
    elif tag == "Twin   /   gallery rooms":
        for side in (-1, 1):
            yield "wardrobe", 1.532 * side, 5.083, 0.62, 0.22, 0.076
            yield "nightstand", 0.708 * side, 0.56, 0.25, 0.19, 0.046
    elif tag.startswith("Twin"):
        for side in (-1, 1):
            yield "wardrobe", 1.516 * side, 5.249, 0.62, 0.18, 0.076
    else:
        for side in (-1, 1):
            yield "nightstand", 0.766 * side, 0.39, 0.22, 0.21, 0.028
        yield "fridge", 0, 0.39, 0.31, 0.21, 0.02


def ottomans(tag):
    if tag.endswith("Botany"):
        yield -0.267, 1.852
    elif tag == "Twin   /   gallery rooms":
        for side in (-1, 1):
            yield side * 0.594, 2.17


def planes(mesh):
    """Group by facing so that interpenetrating surfaces still give a signed gap."""
    vertices = [v.co.copy() for v in mesh.vertices]
    return tuple(
        BVHTree.FromPolygons(vertices, [p.vertices[:] for p in mesh.polygons if sign * p.normal.z > 0.99])
        for sign in (1, -1)
    )


def inspect(part, tag, trees, floors, bearing, eps, totals, errors):
    top, bottom = trees

    def check(kind, x, y, gap):
        totals[kind] += 1
        if abs(gap) > eps:
            errors.append((part.obj.name, kind, (round(x, 4), round(y, 4)), round(gap * 1000, 3)))

    def join(kind, x, y, low, high):
        # Probe from inside each part to avoid the adjacent layer.
        a = top.ray_cast((x, y, high), (0, 0, -1), high - low)[0]
        b = bottom.ray_cast((x, y, low), (0, 0, 1), high - low)[0]
        assert a and b, (part.obj.name, kind, x, y, low, high, a, b)
        check(kind, x, y, b.z - a.z)

    def footing(kind, x, y):
        p = bottom.ray_cast((x, y, -0.05), (0, 0, 1), 0.1)[0]
        assert p, (part.obj.name, kind, x, y)
        gap, _ = bearing(floors, part, part.matrix @ p)
        check(kind, x, y, gap)

    for x, y, u, v in beds(tag):
        for dx, dy in product((-1, 1), repeat=2):
            join("mattress", x + 0.16 * dx, y + 0.34 * dy, 0.32, 0.44)
            join("seat", u + 0.07 * dx, v + 0.08 * dy, 0.41, 0.48)
            px, py = u + (0.654 if u > 0 else -0.654) + 0.073 * dx, v + 0.207 + 0.08 * dy
            join("desk cover", px, py, 0.79, 0.824)
            join("paper", px, py, 0.824, 0.835)

    for name, x, y, w, d, height in plinths(tag):
        for dx, dy in product((-w, w), (-d, d)):
            footing("plinth", x + dx, y + dy)
            join(name, x + dx, y + dy, 0.005, height + 0.012)

    for x, y in ottomans(tag):
        for dx, dy in product((-0.08, 0.08), repeat=2):
            footing("ottoman", x + dx, y + dy)

    if tag.startswith("Single"):
        x = 0.189 if tag.endswith("Botany") else -0.189
        for dx, dy in product((-0.07, 0.07), (-0.05, 0.05)):
            for z in (0.812, 0.855, 0.899, 0.947):
                join("books", x + dx, 0.57 + dy, z - 0.024, z + 0.021)


def verify_books(tag, mesh):
    """Count face corners in the two pickup regions used by book_source.gd."""
    def corners(x, y, z, w, d, h):
        points = {
            v.index for v in mesh.vertices
            if abs(v.co.x - x) < w / 2 and abs(v.co.y - y) < d / 2 and abs(v.co.z - z) < h / 2
        }
        return sum(loop.vertex_index in points for loop in mesh.loops)

    if tag.startswith("Single"):
        x = 0.189 if tag.endswith("Botany") else -0.189
        assert corners(x, 0.57, 0.967, 0.348, 0.3, 0.042) == 24, tag
    elif tag == "Twin   /   gallery rooms":
        for side in (-1, 1):
            assert corners(side * 2.095, 2.945, 1.62, 0.299, 0.074, 0.299) == 48, (tag, side)


def audit(graph, placement, floors, bearing, eps, errors):
    # The floor is independent of the kit, so test each placement in world space.
    trees = {}
    groups, totals = Counter(), Counter()
    for inst in graph.object_instances:
        if inst.object.type != "MESH" or inst.object.hide_render:
            continue
        source = inst.object.original.data.name
        tag = next((k for k in ROOMS if source.startswith("East 1   /   " + k)), None)
        if tag is None:
            continue
        groups[tag] += 1
        part = placement(inst)
        if part.mesh not in trees:
            verify_books(tag, part.mesh)
            trees[part.mesh] = planes(part.mesh)
        inspect(part, tag, trees[part.mesh], floors, bearing, eps, totals, errors)
    print("Bedroom contacts", dict(groups), dict(totals))
    assert groups == ROOMS, groups
    assert sum(totals.values()) == 25_216, totals
