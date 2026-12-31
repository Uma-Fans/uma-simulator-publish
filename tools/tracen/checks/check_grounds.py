"""Check selected grounds, coach and garden clearances in a reopened campus.

Run with blender -b "art/tracen-academy/Tracen Academy.blend" --python-exit-code 1 -P tools/tracen/checks/check_grounds.py.
No scene data is modified. The checks require the complete assembled model.
"""

import sys
from functools import cached_property
from itertools import pairwise, product
from math import ceil, cos, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from queries.floor_queries import Floors


class Placement:
    """Keep the evaluated mesh and each instance's own transform."""

    def __init__(self, instance):
        self.obj = instance.object.original
        self.matrix = instance.matrix_world.copy()
        self.mesh = instance.object.data
        self.corners = [Vector(corner) for corner in instance.object.bound_box]

    @cached_property
    def bounds(self):
        corners = [self.matrix @ v for v in self.corners]
        return [(min(axis), max(axis)) for axis in zip(*corners)]

    @cached_property
    def bvh(self):
        mesh = self.mesh
        points = [self.matrix @ v.co for v in mesh.vertices]
        triangles = [t.vertices[:] for t in mesh.loop_triangles]
        if self.obj.name.startswith("Cycle shelter"):
            # Tyres and kickstands intentionally meet the asphalt slab and stripes.
            # Include the wheel channels all the way down to their attachment points.
            triangles = [t for t in triangles if max(points[i].z for i in t) > 0.065]
        return BVHTree.FromPolygons(points, triangles, all_triangles=True)


def check_crossings(walks, shelter, bridge, problems):
    down = Vector((0, 0, -1))
    for x, y in product((-129, 71), (-91.487, -59.487, -123.487)):
        heights = []
        for j in range(-24, 25):
            start = Vector((x, y + j / 10, 0.12))
            hits = [p.bvh.ray_cast(start, down, 0.12)[0] for p in walks]
            heights.append(max((hit.z for hit in hits if hit is not None), default=0))
        if min(heights) <= 0 or max(heights) - min(heights) > 0.006:
            problems.append(f"Garden junction at {(x, y)}: {min(heights):.4f} to {max(heights):.4f} m")
    for s in (-1, 1):
        for j, offset in enumerate((4.428, 4.12, 3.812, 3.55), 1):
            start = Vector((-163 + s * offset, -81.35, 0.65))
            point = shelter.bvh.ray_cast(start, down, 0.65)[0]
            if point is None or abs(point.z - (0.055 + 0.1145 * j)) > 0.001:
                problems.append(f"Uneven tea shelter steps below {start}: {point}")
        for side in (-1, 1):
            start = Vector((44.33, 25.633 + s * 6.364, 0.3))
            if bridge.bvh.ray_cast(start, Vector((side, 0, 0)), 2.35)[0] is not None:
                problems.append(f"Bridge entrance pinched by lamp at {start}, side {side}")
        for j in range(7):
            start = Vector((44.33, 25.633 + s * (6.29 + j * 0.1), 0.3))
            point = bridge.bvh.ray_cast(start, down, 0.3)[0]
            if point is None or abs(point.z - (0.176 - 0.117 * (0.03 + j * 0.1) / 0.70)) > 0.001:
                problems.append(f"Uneven bridge approach below {start}: {point}")


def check_equipment(select, problems):
    """Measure the actual supports, independently of the parent mesh bounds."""
    foot_count = weight_count = support_count = 0

    def foot(part, x, y, floor):
        nonlocal foot_count
        # Sweep horizontally just above the finished floor, clear of the
        # court slab which is part of the very same mesh as its benches.
        origin = part.matrix @ Vector((x + 0.16, y, floor + 0.001))
        direction = part.matrix.to_3x3() @ Vector((-1, 0, 0))
        if part.bvh.ray_cast(origin, direction, 0.16)[0] is None:
            problems.append(f"{part.obj.name} missing foot below {part.matrix @ Vector((x, y, floor))}")
        foot_count += 1

    for stand in select("Vocal ensemble • reading stand", 27) + select("Vocal ensemble • conductor", 1):
        for angle in (0, tau / 3, 2 * tau / 3):
            foot(stand, 0.261 * cos(angle), 0.261 * sin(angle), 0)
    for table in select("Salon table", 12):
        for x, y in product((-0.667, 0.667), (-0.145, 0.145)):
            foot(table, x, y, 0)
    for court in select("Tennis • regulation doubles", 2):
        for side in (-1, 1):
            foot(court, 0, side * 6.395, 0.046)
            for offset in (-1.261, 1.261):
                foot(court, side * 3.172 + offset, 7.842, 0.046)
            for y in (6.891, 7.811):
                foot(court, side * 0.495, y, 0.046)
    for press in select("Strength • plate-loaded press", 8):
        for x in (-0.219, 0.219):
            foot(press, x, -0.806, 0.052)
    up = Vector((0, 0, 1))
    for rack in select("Strength • dumbbell A-frame", 6):
        for x, y in product((-1.326, 1.326), (-0.49, 0.49)):
            foot(rack, x, y, 0.052)
        # Sweep through the opening between the tiers, from the centre of
        # the rack towards each brace. The furthest plate reaches 1.285 m.
        for end, side in product((-1, 1), repeat=2):
            origin = rack.matrix @ Vector((end * 1.1, side * 0.15, 0.84))
            direction = rack.matrix.to_3x3() @ Vector((end, 0, 0))
            hit, _, _, distance = rack.bvh.ray_cast(origin, direction, 0.29)
            if hit is None or distance < 0.185:
                problems.append(f"{rack.obj.name} misplaced brace at {hit} seen from {origin}")
            support_count += 1
        for side, tier, i in product((-1, 1), range(2), range(9)):
            x = 0.29 * (i - 4)
            y = side * (0.321 - 0.144 * tier)
            z = 0.537 + 0.417 * tier
            # Probe the shelf between the discs, then the exposed bottom
            # of the outer disc beyond the shelf. Their heights must match.
            top = rack.bvh.ray_cast(rack.matrix @ Vector((x, y, z + 0.05)), -up, 0.08)[0]
            bottom = rack.bvh.ray_cast(rack.matrix @ Vector((x, y + side * 0.131, z - 0.05)), up, 0.08)[0]
            if top is None or bottom is None or abs(top.z - bottom.z) > 0.001:
                problems.append(f"{rack.obj.name} shelf {top}, dumbbell {bottom}")
            weight_count += 1
    print(f"Tested {foot_count} equipment feet, {support_count} braces and {weight_count} dumbbell contacts")


def check_canopy(station, problems):
    """The roof and soffit must share edges all the way across each arc."""
    mesh = station.obj.data
    for sign, height in ((1, 2.854), (-1, 2.771)):
        strips = sorted(
            (f for f in mesh.polygons if f.center.z > 2.4 and f.area > 0.6 and sign * f.normal.z > 0.8),
            key=lambda f: f.center.y,
        )
        if len(strips) != 24 or not all(f.use_smooth for f in strips):
            problems.append(f"{station.obj.name} expected 24 smooth roof strips at {height} m")
            continue
        # The campus exporter reads the corner normals. A marked sharp
        # edge can break a reflection even when both vertices are shared.
        normals = [
            {v: mesh.corner_normals[i].vector.copy() for v, i in zip(f.vertices, f.loop_indices)}
            for f in strips
        ]
        for a, b in pairwise(normals):
            shared = a.keys() & b.keys()
            if len(shared) != 2 or any((a[i] - b[i]).length > 0.0001 for i in shared):
                problems.append(f"{station.obj.name} split roof seam at {height} m")
                break
        points = [mesh.vertices[i].co for f in strips for i in f.vertices]
        if any(abs(v.z - height + 0.294 * v.y**2) > 0.0001 for v in points):
            problems.append(f"{station.obj.name} distorted roof section at {height} m")
        if min(v.y for v in points) > -1.07 or max(v.y for v in points) < 1.07:
            problems.append(f"{station.obj.name} roof misses an eave at {height} m")


def check_outdoor_fittings(select, problems):
    for station in select("Station   /   curved canopy", 2):
        check_canopy(station, problems)
    # The paper ribs must be open. Solid end discs crossing the shade
    # would add a stack of invisible horizontal collision planes.
    for lantern in select("Ribbed paper lantern", 2):
        if any(face.area >= 0.04 for face in lantern.obj.data.polygons):
            problems.append(f"{lantern.obj.name} has a solid disc across the shade")
    # Preserve the two load-bearing ends of the curved seat shell. The
    # exporter tests source polygon area before triangulating the caps.
    for seat in select(("Grandstand • formed shell", "Team stand • formed shell"), 408):
        ends = [f.normal.x for f in seat.obj.data.polygons if f.area >= 0.04]
        if not any(n > 0.99 for n in ends) or not any(n < -0.99 for n in ends):
            problems.append(f"{seat.obj.name} missing end-cap collision")
    # All four sprint rails stand on the stone pads under the timing
    # displays. Sweep just above the pad and in front of the upright.
    for gantry in select("Course • timing display", 2):
        for side in (-1, 1):
            start = gantry.matrix @ Vector((side * 2.97, -0.31, 0.88))
            direction = gantry.matrix.to_3x3() @ Vector((0, 1, 0))
            if gantry.bvh.ray_cast(start, direction, 0.11)[0] is None:
                problems.append(f"{gantry.obj.name} unsupported sprint rail near {start}")
    pool = select("Pool • mosaic basin", 1)[0]
    for i in range(6):
        # Look for the metal foot in the 13.5 mm gap above the tile.
        start = pool.matrix @ Vector((-6.25 + i * 2.5, -13.26, 1.665))
        if pool.bvh.ray_cast(start, Vector((0, 1, 0)), 0.1)[0] is None:
            problems.append(f"Floating starting block near {start}")
    for lane in select("Aquatics • segmented lane line", 5):
        for side in (-1, 1):
            # Outside the radius of the cable but inside the ferrule.
            start = lane.matrix @ Vector((0.068, side * 12.47, 0.14))
            if lane.bvh.ray_cast(start, Vector((0, 0, -1)), 0.14)[0] is None:
                problems.append(f"{lane.obj.name} missing lane socket below {start}")


def check_interference(graph):
    placements = [
        Placement(i) for i in graph.object_instances if i.object.type == "MESH" and not i.object.hide_render
    ]
    problems = []

    def select(prefix, count=None, collection=None):
        found = [
            p
            for p in placements
            if p.obj.name.startswith(prefix)
            and (collection is None or any(c.name.startswith(collection) for c in p.obj.users_collection))
        ]
        if not found or (count is not None and len(found) != count):
            raise AssertionError(
                f"Expected {count or 'some'} {prefix!r} in {collection or 'scene'}, found {len(found)}"
            )
        return found

    def clear(label, left, right):
        tested = 0
        for a, b in product(left, right):
            if any(hi < lo2 or hi2 < lo for (lo, hi), (lo2, hi2) in zip(a.bounds, b.bounds)):
                continue
            tested += 1
            overlaps = a.bvh.overlap(b.bvh)
            if overlaps:
                problems.append(f"{label}: {a.obj.name} meets {b.obj.name} ({len(overlaps)} triangle pairs)")
        print(f"{label}: {len(left) * len(right)} placement pairs, {tested} overlapping bounds tested by BVH")

    check_equipment(select, problems)
    check_outdoor_fittings(select, problems)
    trees = select("Zelkova • ")
    guards = select("Street   /   cast iron root guard", 16)
    for guard in guards:
        center = guard.matrix.translation.xy
        roots = [t for t in trees if (center - t.matrix.translation.xy).length < 0.01]
        if len(roots) != 1:
            problems.append(f"{guard.obj.name}: expected one tree centred in the well, found {len(roots)}")
    clear("Covered links", trees, select("Covered link   /   garden gates", 4))
    hall = select("Barrel hall • salmon", 1)
    clear(
        "Rehearsal hall",
        trees,
        hall + select("Rehearsal • picture windows", 24) + select("Rehearsal • ground floor fanlights", 16)
        + select("Rehearsal • shallow fanlights", 32),
    )
    # The landing used to overlap the gallery by 22.5 mm. Recessing both
    # halves at the join would leave a slit down the middle of the gallery.
    # Probe the original support faces used by the collision exporter.
    mesh = hall[0].obj.data
    floor = BVHTree.FromPolygons(
        [v.co for v in mesh.vertices],
        [p.vertices[:] for p in mesh.polygons if p.area >= 0.15 and p.normal.z > 0.99],
    )
    for z, x, j in product((4.358, 8.514), (-0.0002, 0, 0.0002), range(12)):
        origin = Vector((x, -3.5 - j * 0.5, z + 0.04))
        hit = floor.ray_cast(origin, Vector((0, 0, -1)), 0.08)[0]
        if hit is None or abs(hit.z - z) > 0.0001:
            problems.append(f"Rehearsal gallery has no support below {origin}")
    # A downward floor ray that starts inside a full-height pier can still
    # find the floor. Sweep across both open doorways at three heights.
    for side in (-1, 1):
        for x, z in product((-46.2, -45.6, -45, -44.4, -43.8), (0.15, 1.2, 2.35)):
            start = Vector((x, 172 + side * 12, z))
            hit, *_ = hall[0].bvh.ray_cast(start, Vector((0, -side, 0)), 5)
            if hit is not None:
                problems.append(f"Rehearsal hall doorway blocked at {hit}")
        for i in range(21):
            y = (158.36 if side < 0 else 184) - side * i * 0.1
            hit, *_ = hall[0].bvh.ray_cast(Vector((-45, y, 0.2)), Vector((0, 0, -1)), 0.18)
            if hit is None:
                problems.append(f"Missing rehearsal hall paving at Y={y:.2f}")
                break
    clear("Amphitheater terraces", trees, select("Theatre • orchard terraces", 1))
    clear("Amphitheater seating", trees, select("Theatre • upper circle and radial aisles", 1))
    clear("Western club trees", trees, select("Pavilion and stair", 7) + select("Club porch", 1))
    walks = select(
        (
            "East circuit", "West circuit", "West gravel circuit", "Armillary walk", "Stone garden return",
            "East middle lane", "West middle lane", "East northern link", "West northern link",
            "East southern link", "West southern link",
        ),
        11,
    )
    clear("Garden lantern bases", select("Louvred promenade lamp", 59), walks)
    clear("Garden borders", select("Flowering drift", 390), walks)
    # The export uses pre-modifier polygons. A wider chamfer on the
    # cambered planks changes support at the 0.5 m navigation samples.
    deck = select("Cambered cedar footbridge", 1)[0].obj.data
    tops = [p for p in deck.polygons if p.area > 0.5 and p.normal.z > 0.999]
    assert len(tops) == 63, f"Found {len(tops)} bridge treads"
    for top in tops:
        ys = [deck.vertices[i].co.y for i in top.vertices]
        assert abs(max(ys) - min(ys) - 0.188) < 0.0001, top.center
    # Test both inner rail faces at all ten bays in local coordinates.
    # The narrow post ends must lie behind a continuous collision strip.
    for side in (-1, 1):
        inner = sorted(
            (p for p in deck.polygons if p.area >= 0.15 and p.center.x * side > 1
             and p.normal.x * side < -0.9 and len(p.vertices) == 4
             and max(deck.vertices[i].co.y for i in p.vertices)
             - min(deck.vertices[i].co.y for i in p.vertices) > 1),
            key=lambda p: p.center.y,
        )
        assert len(inner) == 10, f"Missing bridge rail on side {side}"
        for left, right in pairwise(inner):
            assert len(set(left.vertices) & set(right.vertices)) == 2, left.center
        ends = [abs(deck.vertices[i].co.x) for p in inner for i in p.vertices]
        assert min(ends) > 1.19 and max(ends) > 1.89, (min(ends), max(ends))
    bridge = select("Bridgehead   /   lanterns", 1)[0]
    wedges = [p for p in bridge.obj.data.polygons if len(p.vertices) == 3 and p.normal.z > 0.9]
    assert len(wedges) == 4 and all(p.area >= 0.15 for p in wedges), "Unprotected bridge corner"
    ramps = [
        t for t in bridge.obj.data.loop_triangles
        if len(bridge.obj.data.polygons[t.polygon_index].vertices) == 4
        and 0.95 < t.normal.z < 0.99 and t.area >= 0.15
    ]
    assert len(ramps) == 4 and all(t.area < 1.5 for t in ramps), "Bridge ramp changed door occluders"
    check_crossings(walks, select("Cypress shelter   /   platform", 1)[0], bridge, problems)
    dining = "06   /   Dining room and garden lodges"
    clear(
        "Dining wings",
        trees,
        select("Flat roof", 2, dining)
        + select("Pier", 34, dining)
        + select("Oak servery", 1)
        + select("Refectory   /   wall posts", 1),
    )
    borders = select("Stone border", 60, "Inner gardens")
    clear("Flower borders", trees, borders)
    # Probe the sloping face and crown on both sides of the raised bed.
    # A visible strip below the export threshold leaves a collision seam.
    for bed in borders:
        for side, (y, level) in product((-1, 1), ((0.3985, 0.0955), (0.344, 0.139))):
            start = bed.matrix @ Vector((0, side * y, 0.2))
            point, normal, index, _ = bed.bvh.ray_cast(start, Vector((0, 0, -1)), 0.2)
            if point is None or abs(point.z - level) > 0.001:
                problems.append(f"{bed.obj.name} missing bevel or crown below {start}")
            elif normal.z < 0.52:
                problems.append(f"{bed.obj.name} too steep for walk links at {point}")
            elif bed.mesh.polygons[bed.mesh.loop_triangles[index].polygon_index].area < 0.15:
                problems.append(f"{bed.obj.name} narrow collision surface at {point}")
    paving = select("Tactile paving", 1)
    clear("Street trees", trees + guards, paving)
    clear("Bus stops", select("Bus   /   departures", 2) + select("Station   /   curved canopy", 2), paving)
    # Rounded leather caps must retain real collision on both sides.
    # A heavy bevel can silently drop them below the export area cutoff.
    arms = select("Armrest   /   ", 16)
    for arm in arms:
        sides = [f.normal.y for f in arm.obj.data.polygons if f.area >= 0.04]
        if not any(n > 0.99 for n in sides) or not any(n < -0.99 for n in sides):
            problems.append(f"{arm.obj.name} missing collision on the stowed arm")
    clear("Cabin curtains", select("Curtain   /   gathered rose", 14), select("Coach   /   contoured", 29))
    clear(
        "Bicycle racks",
        select("Cycle shelter   /   rails", 4),
        select(("City bicycle   /", "Commuter   /"), 40, "Main gate"),
    )
    clear("Gatehouse desk", select("Desk", 1, "Gate lodge"), select("Gatehouse   /   information", 1))
    clear("Gatehouse planting", select("Fern", 2, "Gate lodge"), select("Timetable bench", 1))
    clear("Pond benches", select("Waterside seat", 4), select("Rock garden", collection="East walks"))
    clear(
        "Lane benches",
        select("Lane bench", 10, "Inner gardens"),
        select("Recycling point", 10, "Inner gardens"),
    )
    return problems


# Supplement check_paths.py with longer runs around the arrival street and beyond the campus.
ROUTES = {
    "Coach door to last row": [
        (-33.248, -5.9, 0.043),
        (-33.248, -6.553, 0.12),
        (-33.248, -7.549, 1.068),
        (-42.269, -7.567, 1.068),
    ],
    "School crossing": [(0, -24, 0.04), (0, 0, 0.04)],
    "Arrival pavement": [
        (-241, -4.961, 0.054),
        (-15.2, -4.961, 0.054),
        (-14.71, -5.285, 0.054),
        (-11.23, -5.285, 0.054),
        (-10.94, -4.961, 0.054),
        (10.94, -4.961, 0.054),
        (11.23, -5.285, 0.054),
        (14.71, -5.285, 0.054),
        (15.2, -4.961, 0.054),
        (241, -4.961, 0.054),
    ],
    "South pavement west": [(-238, -22.42, 0.05), (-4.74, -22.42, 0.05)],
    "South pavement east": [(4.74, -22.42, 0.05), (238, -22.42, 0.05)],
    "West walk": [(-16.899, 8, 0.03), (-16.899, 55.02, 0.03), (-9.947, 55.02, 0.04)],
    "East walk": [(16.899, 8, 0.03), (16.899, 55.02, 0.03), (9.947, 55.02, 0.04)],
    "Pergola": [(30.621, 97.4, 0.049), (30.621, 109.26, 0.049)],
    "West Park": [(-292.25 + i, -36.11 + 1.396 * sin(i * 0.185), 0.183) for i in range(-38, 39)],
    "Maple Street": [(254.1, 11.32, 0.147), (330.2, 11.32, 0.147)],
    "Station square": [(254.1, -22.63, 0.147), (330.2, -22.63, 0.147)],
}

# Sample both sides of each stair's centre rail, including the joint at the landing.
for bank, centre in (("south", 99.34), ("north", 138.66)):
    for lane, y in (("left", centre - 0.53), ("right", centre + 0.53)):
        ROUTES[f"Amphitheater {bank} stair {lane}"] = [
            (104.2, y, 0.028),
            (103.78, y, 0.028),
            (91.625, y, 4.36),
            (90.7, y, 4.36),
        ]


def check_route(grid, path):
    """Return the first blocked or unsupported sample on this route."""
    for a, b in pairwise(path):
        start, end = Vector(a), Vector(b)
        direction = end - start
        side = Vector((-direction.y, direction.x, 0)).normalized()
        count = ceil(direction.length / 0.24)
        for i in range(count + 1):
            for offset in (-0.24, 0, 0.24):
                point = start.lerp(end, i / count) + side * offset
                obj, height = grid.below(point)
                if obj is None or abs(height - point.z) > 0.25:
                    where = tuple(round(v, 3) for v in point)
                    return f"{where} met {obj.name if obj else 'no floor'} at Z {height:.3f}"


def main():
    graph = bpy.context.evaluated_depsgraph_get()
    problems = check_interference(graph)
    grid = Floors(graph)
    for name, route in ROUTES.items():
        issue = check_route(grid, route)
        if issue:
            problems.append(f"{name}: {issue}")
    if problems:
        raise AssertionError("\n".join(problems))
    print(f"Grounds clearance checks and {len(ROUTES)} additional routes passed.")


if __name__ == "__main__":
    main()
