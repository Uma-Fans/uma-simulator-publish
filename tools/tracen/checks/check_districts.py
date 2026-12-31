"""Read-only clearance checks for the sports, western club and rooftop districts.

Open the assembled academy in Blender before running. Tests use evaluated
world-space triangles, including modifiers and the transforms of linked meshes.
Only selected pairs which should stay separate are tested. This is not an
all-pairs collision test. Routes also check the surrounding campus geometry.
"""

import re
import sys
from functools import cache
from itertools import combinations, pairwise, product
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_residences import inspect
from queries import mitres
from queries.floor_queries import Floors

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import junctions


def routes(pavilions):
    """Use the saved placements of houses A–G without running a builder."""
    door = [(0, -7.3, 0.04), (0, -6.762, 0.04), (0, -6.319, 0.249), (0, -3.118, 0.249)]
    upper = door + [(0, -2.25, 0.249), (0, 2.717, 3.729), (0, 3.13, 3.729)]
    for house in pavilions:
        owners = [c.name[0] for c in house.original.users_collection if re.match(r"^[A-G] +/", c.name)]
        assert len(owners) == 1, (house.name, owners)
        name = owners[0]
        for j, side in enumerate((-1, 1), 1):
            for floor, path in enumerate((door, upper), 1):
                end = (2.13 * side, *path[-1][1:])
                yield f"{name}{floor}{j} threshold", [house.matrix_world @ Vector(p) for p in path + [end]]
    porch = [(-100.5, 77, 0.04), (-100.5, 78.7, 0.482), (-100.5, 79.91, 0.482)]
    yield "Club lounge", porch + [(-99.47, 79.91, 0.482), (-99.47, 85, 0.482)]
    yield "Club changing room", porch + [(-104.97, 79.91, 0.482), (-104.97, 84, 0.482)]
    yield (
        "Viewing platform",
        [
            (78, 189, 0.04),
            (78, 191, 0.04),
            (7, 191, 0.04),
            (7, 194.1, 0.04),
            (7, 200.5, 3.2),
            (7, 205.17, 3.2),
            (-3.16, 205.17, 3.2),
            (-5.8, 205.17, 4.56),
            (-19, 204, 4.56),
        ],
    )
    yield "Course crossing", [(78, 189, 0.04), (78, 244, 0.052), (57, 244, 0.052)]
    yield "Terrace aisle", [(-27.4, 117.44, 13.977), (-27.4, 125.72, 13.977)]
    yield "East roof landing", [(29, 117.48, 13.84), (29, 125.2, 13.84), (25.83, 125.2, 13.84)]


@cache
def triangles(obj, section=None):
    """Return a world-space tree and its source triangles for diagnostics."""
    mesh = obj.data
    verts = [obj.matrix_world @ v.co for v in mesh.vertices]
    faces = [tuple(t.vertices) for t in mesh.loop_triangles]
    if section == "rungs":
        # The score card is bolted to the near upright. Only the rear ladder
        # steps should remain separate. Object-local dimensions in metres.
        faces = [
            face for face in faces if all(mesh.vertices[i].co.y > 7.26 and mesh.vertices[i].co.z < 1.87 for i in face)
        ]
    elif section == "wall":
        # The steel uprights are bedded into the store floor.
        faces = [face for face in faces if all(209.1 < verts[i].y < 209.27 for i in face)]
    assert faces, (obj.name, section, "no triangles selected")
    return BVHTree.FromPolygons(verts, faces, all_triangles=True), verts, faces


def contact(a, b, section):
    left, va, fa = triangles(a)
    right, vb, fb = triangles(b, section)
    hits = left.overlap(right)
    if not hits:
        return None
    i, j = hits[0]
    # Midpoint of the first two intersecting triangles' shared bounds.
    p = [va[k] for k in fa[i]]
    q = [vb[k] for k in fb[j]]
    xyz = []
    for u, v in zip(zip(*p), zip(*q)):
        lo, hi = max(min(u), min(v)), min(max(u), max(v))
        xyz.append(round(0.5 * (lo + hi), 4))
    return f"{a.name} × {b.name} near {tuple(xyz)} ({len(hits)} triangle pairs)"


def check_guards(objects, houses, failures):
    # Match export_campus.collision_faces on the raw mesh, before the bevel
    # modifier. A visible handrail alone has no face large enough to catch a fall.
    guards = [o for o in objects if o.name.startswith("Stair guard")]
    if len(guards) != len(houses):
        failures.append(f"Expected seven solid stair guards, got {len(guards)}")
    for house in houses:
        attached = [o for o in guards if o.matrix_world == house.matrix_world]
        if len(attached) != 1:
            failures.append(f"{house.name}: missing or misplaced guard")
            continue
        mesh = attached[0].data
        wall = BVHTree.FromPolygons(
            [v.co for v in mesh.vertices], [f.vertices[:] for f in mesh.polygons if f.area >= 0.15]
        )
        for z, t in product((3.88, 4.29, 4.68), (-0.75, 0, 0.75)):
            for start, direction in [
                ((t, -0.8, z), (0, 1, 0)),
                ((-1.12, 1 + 2 * t, z), (1, 0, 0)),
                ((1.12, 1 + 2 * t, z), (-1, 0, 0)),
            ]:
                if wall.ray_cast(Vector(start), Vector(direction), 0.24)[0] is None:
                    failures.append(f"{house.name}: unguarded stair edge near {start}")


def check_seats(benches, terraces, failures):
    bank = triangles(terraces)[0]
    for bench in benches:
        for slot in range(12):
            origin = bench.matrix_world @ Vector(((slot / 11 - 0.5) * 7.15, 0, 5))
            hit = bank.ray_cast(origin, Vector((0, 0, -1)), 5)[0]
            if hit is not None and hit.z > 0.505:
                failures.append(f"{bench.name} seat {slot} below terrace at {hit}")
    for offset in (-16.92, -5.7, 5.7, 16.92):
        row = []
        for bench in benches:
            if abs(bench.matrix_world.translation.y - 119 - offset) < 0.01:
                bounds = [(bench.matrix_world @ Vector(v)).x for v in bench.bound_box]
                row.append((min(bounds), max(bounds)))
        row.sort()
        if len(row) != 10 or any(b[0] - a[1] < 1.469 for a, b in pairwise(row)):
            failures.append(f"Insufficient bench clearance at offset {offset}: {row}")


def check_paving(plaza, deck, failures):
    # Test the raw faces as well as the visible walking surface. A narrow
    # second layer could otherwise hide an underside from a downward ray.
    for face in plaza.original.data.polygons:
        if face.normal.z >= -0.99 or face.area < 0.15:
            continue
        center = plaza.matrix_world @ face.center
        # Exclude the two solid stage stairs at X = 113.56 m.
        if center.x > 115 and 0.028 < center.z < 0.05:
            failures.append(f"Floating plaza finish at {center}")
            break
    surface = triangles(plaza)[0]
    for x, y, dx in product(range(116, 147, 5), (96.36, 141.64), (-0.16, 0, 0.16)):
        origin = Vector((x + dx, y, 0.1))
        hit = surface.ray_cast(origin, Vector((0, 0, -1)), 0.1)[0]
        if hit is None or abs(hit.z - 0.042) > 0.001:
            failures.append(f"Uneven plaza paving below {origin}: {hit}")
    deck_tree = triangles(deck)[0]
    joints = [78.572 + 0.216 * j for j in range(10)] + [80.9425 + 0.215 * j for j in range(7)]
    for y in joints:
        origin = Vector((-100.5, y, 0.5))
        if deck_tree.ray_cast(origin, Vector((0, 0, -1)), 0.025)[0] is None:
            failures.append(f"Deep deck joint at {origin}")


def check_window_contacts():
    """Trace each side of every distinct contact profile against the source art."""
    def tree(mesh, limit):
        points = [v.co for v in mesh.vertices]
        faces = [t.vertices[:] for t in mesh.loop_triangles if mesh.polygons[t.polygon_index].area >= limit]
        return BVHTree.FromPolygons(points, faces, all_triangles=True)

    seen = set()
    tested = placements = 0
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        art = obj.data.get("display_mesh")
        if not art or not (art.get("closed_bay") or obj.name.startswith((
            "Rehearsal • shallow fanlights", "Rehearsal • ground floor fanlights",
            "Gallery • arched lights", "Natatorium • arched sidelights",
        ))):
            continue
        placements += 1
        if obj.data in seen:
            continue
        seen.add(obj.data)
        limit = 0.15 if art.get("closed_bay") else 0.04
        before, after = (tree(m, limit) for m in (art, obj.data))
        height = max(v.co.z for v in art.vertices)
        for i, j, sign in product(range(41), range(61), (-1, 1)):
            origin = Vector(((i - 20) * 0.139, 2 * sign, (j + 0.5) * height / 61))
            direction = Vector((0, -sign, 0))
            a, b = (t.ray_cast(origin, direction)[3] for t in (before, after))
            if a is None or b is None:
                assert a == b, (obj.name, origin, a, b)
            else:
                assert abs(a - b) < 0.0001, (obj.name, origin, a, b)
            tested += 1
    assert (len(seen), placements) == (14, 210), (len(seen), placements)
    print("Window rays", tested, len(seen), placements)


def check_arch_feet(bay):
    """Check the curved arch springings separately from the rectangular joints."""
    for side, edge in product((-1, 1), repeat=2):
        x = side * 1.84 + edge * 0.425
        for z, front in ((0.62, -0.1), (0.7, -0.088)):
            hit, point, _, _ = bay.ray_cast((x, -0.5, z), (0, 1, 0))
            assert hit and abs(point.y - front) < 0.0001, (bay.name, x, z, point)


def check_oriel_roofs(cornices, arches):
    """The dining bays project into the garden and never across the flat roof."""
    for pair in (cornices, arches):
        assert min(o.location.x for o in pair) < 0 < max(o.location.x for o in pair)
    for obj in cornices:
        side = 1 if obj.location.x > 0 else -1
        inward = [side * v.co.x for v in obj.data.vertices if v.co.z > 4]
        assert max(inward) <= 0.241, (obj.name, "roof crosses the parapet", max(inward))
        for y in (-4, 0, 4):
            hit, point, normal, _ = obj.ray_cast((-3 * side, y, 6), (0, 0, -1))
            assert hit and abs(point.z - 5.294) < 0.001 and normal.z > 0.99, (obj.name, point)
    for arch in arches:
        # Check the seam at both ends and across the former six-metre break.
        for x in (-2.97, -1.5, 0, 1.5, 2.97):
            hit, point, _, _ = arch.ray_cast((x, -0.059, 6), (0, 0, -1))
            assert hit and abs(point.z - 5.782) < 0.001, (arch.name, x, point)
    print("Verified both half-round dining roofs and continuous arch coping")


def check_interfaces(bell, pool, desk):
    """Protect the contact bounds and reject buried full-width worktop faces."""
    points = [bell.matrix_world @ Vector(v) for v in bell.bound_box]
    centre = (2.813, 116.031, 1.127)
    for axis, half in enumerate((0.095, 0.095, 0.067)):
        assert all(abs(abs(v[axis] - centre[axis]) - half) < 0.0001 for v in points), bell.name
    for obj, radius, z in ((bell, 0, 0.134), (pool, 4.4, 0.264), (pool, 1.5, 0.50322)):
        # The raised dish falls 1 mm from its centre to the weir.
        # Sample the middle of a coping segment, away from mortar joints.
        hit, point, _, _ = obj.ray_cast((radius * 0.995, radius * 0.1, z + 0.1), (0, 0, -1))
        assert hit and abs(point.z - z) < 0.0001, (obj.name, point)
    caps = sorted(round(face.center.z, 4) for face in desk.data.polygons
                  if face.area > 0.3 and face.center.z > 0.7 and abs(face.normal.z) > 0.999)
    assert caps == [0.703, 0.7515], f"Unexpected writing desk collision planes: {caps}"


def check_gutters(runs):
    """A zero-overlap report alone would also accept an open or capped trough."""
    for side in (-1, 1):
        corner = Vector((side * (6.4 + 0.633), 134.633, 14.4))
        for direction in (Vector((side, 0, 0)), Vector((0, 1, 0))):
            # Sample each arm right up to the cut, including both locations
            # where the transverse rolled lips used to cross the channel.
            for distance in (0.002, 0.064, 0.094, 0.107, 0.18, 0.24):
                origin = corner + distance * direction
                heights = []
                for obj in runs:
                    local = obj.matrix_world.inverted() @ origin
                    hit, point, _, _ = obj.ray_cast(local, (0, 0, -1), distance=0.5)
                    if hit:
                        heights.append((obj.matrix_world @ point).z)
                assert heights and abs(max(heights) - 14.0635) < 0.001, (origin, heights)
    print("Verified 24 channel depths across the two mitred gutter elbows")


def check():
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    objects = [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.hide_render]
    failures = []
    checked = 0

    def group(prefix, n, room=None):
        found = [
            o.evaluated_get(graph)
            for o in objects
            if o.name.startswith(prefix)
            and (not room or any(c.name.startswith(room + " ") for c in o.users_collection))
        ]
        assert len(found) == n, f"Expected {n} visible {prefix!r} meshes in {room or 'campus'}, found {len(found)}"
        return found

    def separate(label, a, b=None, section=None):
        nonlocal checked
        pairs = combinations(a, 2) if b is None else product(a, b)
        for left, right in pairs:
            issue = contact(left, right, section)
            checked += 1
            if issue:
                failures.append(f"{label} – {issue}")

    check_oriel_roofs(group("Round bay   /   flared limestone cornice", 2), group("Garden salon   /   open arch", 2))
    check_gutters(group("Eaves   /   six-metre folded gutter", 36))
    check_window_contacts()
    check_arch_feet(group("Bay   /   3 floors.002", 1)[0])
    check_interfaces(group("Desk bell   /", 1)[0], group("Reflecting pool •", 1)[0],
                     group("1C · 01  /  Writing desk", 1)[0])
    cones = group("Practice • nested cones", 6)
    separate("Cone stacks", cones)
    separate("Practice storage", cones, group("Quartermaster • stackable tubs", 3))
    separate(
        "Shelf backs", group("Steel storage • adjustable shelving", 4), group("Under the promenade • open", 1), "wall"
    )
    separate("Fitness entrance", group("Path lanterns", 28), group("Fitness • clerestory", 1))
    separate("Arena stage", group("Backstage • road case", 4), group("Gymnasium • proscenium", 1))
    plaza = group("Theatre • tile plaza", 1)
    separate("Amphitheatre", group("Performance • road case", 4), plaza)
    benches = group("Bench • oiled slats", 40)
    terraces = group("Theatre • upper circle and radial aisles", 1)
    separate("Amphitheatre seating", benches, terraces)
    check_seats(benches, terraces[0], failures)
    check_paving(plaza[0], group("Club porch", 1)[0], failures)
    check_guards(objects, group("Pavilion and stair", 7), failures)
    separate("Umpire ladder", group("Tennis • net tensioners", 2), group("Tennis • regulation", 2), "rungs")
    separate("Nursery", group("Foliage tray   /", 5, "B12"), group("Plant   /", 1, "B12"))
    separate("Football changing room", group("Team lockers", 4, "A11"), group("Plant   /", 2, "A11"))
    deck = group("West terrace   /   chestnut boards", 1)
    pots = group("Garden   /   potted bay tree", 4)
    planters = group("Garden   /   flared stone box", 14)
    tables = group("Garden   /   chestnut table", 8)
    separate("Bay pots and planters", pots, planters)
    separate("Bay pots and deck", pots, deck)
    separate("Planters and railing", planters, deck)
    separate("Parasol openings", group("Garden   /   striped canopy", 4), tables)
    separate("Tea service", group("Garden   /   tea set", 5), tables)
    separate("Bistro seating", group("Garden   /   bistro chair", 32), tables)
    print(f"Checked {checked} world-space mesh pairs, 480 seats and seven guards, {len(failures)} issues", flush=True)
    triangles.cache_clear()

    grid = Floors(graph)
    paths = dict(routes(group("Pavilion and stair", 7)))
    assert len(paths) == 34, f"Expected 34 unique routes, got {len(paths)}"
    passed = 0
    for label, points in paths.items():
        try:
            inspect(grid, label, [Vector(p) for p in points])
        except AssertionError as exc:
            failures.append(str(exc))
        else:
            passed += 1
    print(f"Verified {passed} of {len(paths)} district routes", flush=True)
    junctions.check()
    mitres.check()
    if failures:
        raise AssertionError("\n".join(failures))


if __name__ == "__main__":
    check()
