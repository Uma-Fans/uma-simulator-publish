"""Measure bearing gaps and transverse crossings in evaluated campus geometry."""

import sys
from collections import Counter, defaultdict
from functools import lru_cache
from itertools import product
from math import floor
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.geometry import intersect_ray_tri

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_grounds import Placement
from queries import room_contacts
from queries.floor_queries import Floors

# Source mesh names include linked furnishings placed with different object names.
# The second number is the minimum number of independently tested contact patches.
BEARINGS = {
    "1C · 01  /  Bentwood chair": (360, 4),
    "1C · 01  /  Writing desk": (360, 4),
    "1C  /  Teacher desk": (12, 4),
    "Reader’s chair   /   bowed back": (192, 4),
    "Study table   /   pegged": (32, 4),
    "Stacks   /   double bay": (111, 1),
    "Administration   /   writing desk": (38, 4),
    "Cloakroom lockers": (4, 1),
    "Gallery bench": (24, 4),
    "Raked back   /   tip-up": (100, 2),
    "Restoration desk": (3, 4),
    "Round tables": (2, 4),
    "Trainer   /   maple desk": (1, 4),
    "Trainer   /   upholstered swivel chair": (1, 5),
    "Team   /   maple conference table": (1, 4),
    "Folding chair   /   padded": (6, 4),
    "Council   /   president’s arched chair": (1, 4),
    "Council   /   maple tea table": (1, 4),
    "East 1   /   Single   /   Art": (160, 12),
    "East 1   /   Single   /   Botany": (160, 12),
    "East 1   /   Twin   /   gallery rooms": (88, 23),
    "East 1   /   Chairs, task lights": (8, 8),
    "East 1   /   Maple desks": (8, 4),
    "East 1   /   Reception   /   individual mailboxes": (8, 1),
    "East 1   /   Refectory   /   dining": (8, 62),
    "East 1   /   Laundry   /   four drums": (32, 12),
    "Ash chair   /   buttoned velvet": (124, 4),
    "Seat   /   curved ash": (136, 4),
    "Table   /   round maple": (26, 1),
    "Gallery   /   banquet table": (7, 2),
    "Articulated lamp": (19, 1),
    "Easel   /   ": (9, 3),
    "Terrace • deck chair": (2, 4),
    "Slat bench": (40, 4),
    "Upright piano": (3, 7),
    "Grandstand • formed shell": (408, 2),
    "Bench • oiled slats": (40, 4),
    "Infield • adjustable hurdle": (33, 4),
    "Steel storage • adjustable shelving": (7, 4),
    "Performance • speaker stack": (10, 1),
    "Oak slats   /   reading bench": (36, 2),
    "Picnic table • trestles": (12, 4),
    "Directory   /   student guide": (3, 2),
    "Potting bench": (12, 4),
}
# These angled legs must have been sawn through in the bearing plane.
CUTS = (
    "Terrace • deck chair",
    "Easel   /   ",
    "Potting bench",
    "Administration   /   writing desk",
    "Restoration desk",
    "Round tables",
)
EPS = 0.00025


def bearing(floors, part, foot):
    """Highest upward surface underneath the foot, including embedded feet."""
    start = foot + Vector((0, 0, 0.06))
    x, y, z = start
    height = z - 0.12
    name = None
    for cells in (floors.grid[floor(x / 4), floor(y / 4)], floors.wide):
        for x1, x2, y1, y2, z1, z2, other, matrix, inverse, down, length in cells:
            if not (x1 <= x <= x2 and y1 <= y <= y2 and z1 <= z and height <= z2):
                continue
            if other.original == part.obj or other.name.startswith("Fine grass"):
                continue
            hit, p, normal, _ = other.ray_cast(inverse @ start, down, distance=length * 0.05)
            if hit and normal.dot(down) < -0.8 and (h := (matrix @ p).z) > height:
                height = h
                name = other.name
    return foot.z - height, name


@lru_cache(None)
def contacts(mesh, cut):
    """Find load-bearing rings, including open soles and wheel contact edges."""
    low = min(v.co.z for v in mesh.vertices)
    if cut:
        # Rounded rods retain an 8- or 10-sided end face. Check all its
        # vertices, even on the high side of a miscut sloping foot.
        return [
            (face.center.copy(), [mesh.vertices[k].co for k in face.vertices])
            for face in mesh.polygons
            if face.center.z < low + 0.045 and face.normal.z < -0.55 and len(face.vertices) >= 8
        ]
    levels = [low]
    if mesh.name.startswith("Council   /   president"):
        levels.append(low + 0.017)  # front pair on the rug
    points = {v.index: v.co.copy() for v in mesh.vertices if any(abs(v.co.z - h) < 0.00005 for h in levels)}
    # Traverse each connected component on the bearing plane. A ballast
    # plate and a leg with its hidden end cap removed each give one patch.
    neighbours = defaultdict(set)
    for e in mesh.edges:
        a, b = e.vertices
        if a in points and b in points:
            neighbours[a].add(b)
            neighbours[b].add(a)
    patches = {}
    while points:
        todo = {next(iter(points))}
        corners = []
        while todo:
            i = todo.pop()
            if i in points:
                corners.append(points.pop(i))
                todo.update(neighbours[i])
        # A flat-shaded cap may repeat the entire ring of the side mesh
        # to split normals. It is still only one physical foot.
        key = frozenset(p.to_tuple(6) for p in corners)
        patches[key] = (sum(corners, Vector()) / len(corners), corners)
    return patches.values()


def braced(points):
    """At least three non-collinear points bear on the support."""
    return len(points) >= 3 and any(
        abs((points[1] - points[0]).cross(p - points[0]).z) > 1e-6 for p in points[2:]
    )


def supports(floors, part, minimum, cut, errors, totals):
    caps = contacts(part.mesh, cut)
    if len(caps) < minimum:
        errors.append((part.obj.name, "lost bearing patches", len(caps), minimum))
    for centre, corners in caps:
        totals["patches"] += 1
        if cut:
            totals["cuts"] += 1
            # Require a full horizontal cap, including the side farthest
            # from the contact point. A good centre alone can hide a wedge.
            points = [part.matrix @ p for p in [centre, *corners]]
            gaps = [bearing(floors, part, p) for p in points]
            if max(p.z for p in points) - min(p.z for p in points) > EPS:
                totals["bad cuts"] += 1
                errors.append((part.obj.name, "tilted end", tuple(points[0])))
            # Some corners bridge a 1.9 mm parquet joint. Reject *any*
            # buried point, or a shoe balancing on a single line or point.
            on_floor = [p for p, (d, _) in zip(points, gaps) if abs(d) <= EPS]
            gap, floor_name = min(gaps, key=lambda pair: pair[0])
            if abs(gap) <= EPS and not braced(on_floor):
                gap, floor_name = max(gaps, key=lambda pair: pair[0])
        else:
            # A shoe may bridge a plank joint. Check points inside its own
            # footprint before declaring a gap in the supporting surface.
            points = [part.matrix @ centre]
            gap, floor_name = bearing(floors, part, points[0])
            if gap > EPS:
                for p in corners:
                    h, name = bearing(floors, part, part.matrix @ centre.lerp(p, 0.65))
                    if h < gap:
                        gap, floor_name = h, name
        if abs(gap) > EPS:
            totals["suspended" if gap > 0 else "embedded"] += 1
            errors.append(
                (part.obj.name, floor_name, round(gap * 1000, 3), tuple(round(v, 4) for v in points[0]))
            )


def transverse(a, b):
    """Smallest signed excursion across the opposite triangle's plane."""

    def straddle(points, plane):
        p, q, r = plane
        n = (q - p).cross(r - p).normalized()
        d = [n.dot(v - p) for v in points]
        return min(max(d), -min(d))

    return min(straddle(a, b), straddle(b, a))


def triangle(part, i):
    return [part.matrix @ part.mesh.vertices[k].co for k in part.mesh.loop_triangles[i].vertices]


def edge_depth(points, plane, solid):
    """Normal travel of a crossing edge inside the other mesh to its first exit."""
    p, q, r = plane
    normal = (q - p).cross(r - p).normalized()
    depth = 0
    for start, end in zip(points, points[1:] + points[:1]):
        if normal.dot(end - start) > 0:
            start, end = end, start
        if not normal.dot(start - p) > 0 > normal.dot(end - p):
            continue
        axis = (end - start).normalized()
        hit = intersect_ray_tri(p, q, r, axis, start)
        if hit is None:
            continue
        reach = (end - hit).length
        if reach <= EPS:
            continue
        # Advance by 20 micrometres to avoid self-intersecting on entry.
        _, _, _, distance = solid.ray_cast(hit + axis * 0.00002, axis, reach - 0.00002)
        if distance is not None:
            reach = distance + 0.00002
        depth = max(depth, -normal.dot(axis) * reach)
    return depth


def crossings(parts, errors, totals):
    """Measure only triangles that intersect in the world BVHs."""
    cells = defaultdict(list)
    for part in parts:
        near = set()
        for key in product(*(range(floor(a / 3), floor(b / 3) + 1) for a, b in part.bounds)):
            near.update(cells[key])
            cells[key].append(part)
        for other in near:
            if any(min(b, d) - max(a, c) <= EPS for (a, b), (c, d) in zip(part.bounds, other.bounds)):
                continue
            totals["box pairs"] += 1
            hits = part.bvh.overlap(other.bvh)
            depth = excursion = 0
            for i, j in hits:
                a, b = triangle(part, i), triangle(other, j)
                d = transverse(a, b)
                if d > EPS:
                    excursion = max(excursion, d)
                    depth = max(depth, edge_depth(a, b, other.bvh), edge_depth(b, a, part.bvh))
            if excursion > EPS:
                errors.append((part.obj.name, other.obj.name, "crossing depth mm", round(depth * 1000, 3)))
                totals["transverse"] += 1


def rail_joints(graph):
    """Probe the sloping end planes of each main rail and its brass shoe."""
    scene = bpy.context.scene
    stair = next(o for o in scene.objects if o.name.startswith("Dogleg stair   /   maple")).evaluated_get(
        graph
    )
    # The avatar's planted sole follows the lower nose at Y=121.4625.
    # Verify the actual collision vertices independently of the visual bevel.
    mesh = stair.original.data
    edges = Counter()
    for face in mesh.polygons:
        if face.normal.z < 0.999 or abs(abs(face.center.x) - 1.348) > EPS or not 0.99 < face.area < 1.02:
            continue
        ys = [mesh.vertices[i].co.y for i in face.vertices]
        returning = face.center.x > 0
        assert abs(max(ys) - min(ys) - (0.382 if returning else 0.387)) < EPS
        edges[returning, round(max(ys) if returning else min(ys), 4)] += 1
    for i in range(13):
        assert edges[False, round(121.4625 + i * 0.34, 4)] == 2
        assert edges[True, round(125.955 - i * 0.34, 4)] == 2
    print("Main stair tread profiles", sum(edges.values()))
    shoes = [o.evaluated_get(graph) for o in scene.objects if o.name.startswith("Main stairs   /   panelled")]
    assert len(shoes) == 2
    samples = 0
    for shoe, s, post, end in product(shoes, (-1, 1), (-1, 1), (-1, 1)):
        if end == 1 and post == s:
            continue  # the inside handrail now makes a continuous return
        axis = Vector((0, end * 4.475, end * s * 2.275)).normalized()
        x = -1.348 * s + post * 1.158
        y = 121.47 if end < 0 else 125.945
        z = 1 + (2.275 if end > 0 else 2.275 * (1 - s))
        transverse_axis = Vector((1, 0, 0))
        for offset in (
            Vector(),
            0.035 * transverse_axis,
            -0.035 * transverse_axis,
            -0.029 * transverse_axis.cross(axis) * end,
        ):
            joint = Vector((x, y, z)) + offset
            start = joint - axis * 0.038
            for item, depth in ((stair, 0), (shoe, 0.018)):
                target = item.matrix_world.inverted() @ shoe.matrix_world @ start
                hit, point, _, _ = item.ray_cast(target, axis, distance=0.081)
                assert hit and abs((point - target).dot(axis) - (0.038 - depth)) < EPS, (
                    item.name,
                    tuple(joint),
                    (point - target).dot(axis),
                )
            samples += 1
    print("Main stair sloping contacts", samples)
    assert samples == 48


def audit():
    graph = bpy.context.evaluated_depsgraph_get()
    rail_joints(graph)
    floors = Floors(graph)
    errors, parts = [], []
    totals, groups = Counter(), Counter()
    for inst in graph.object_instances:
        if inst.object.type != "MESH" or inst.object.hide_render:
            continue
        source = inst.object.original.data.name
        tag = next((s for s in BEARINGS if source.startswith(s)), None)
        if source == "Workbench":
            # These tables support articulated lamps. Some legs also
            # overlap a soft rug, so only check rigid crossings here.
            parts.append(Placement(inst))
            groups[source] += 1
            continue
        if tag is None and source != "Seat":
            continue
        part = Placement(inst)
        parts.append(part)
        groups[tag or source] += 1
        minimum = BEARINGS[tag][1] if tag else 4
        supports(floors, part, minimum, source.startswith(CUTS), errors, totals)
    crossings(parts, errors, totals)
    room_contacts.audit(graph, Placement, floors, bearing, EPS, errors)
    print(f"{len(parts)} placements, {len(groups)} mesh families: {dict(totals)}")
    for issue in errors:
        print("Contact error", issue, flush=True)
    expected = {tag: n for tag, (n, _) in BEARINGS.items()} | {"Seat": 94, "Workbench": 40}
    assert groups == expected, (groups - Counter(expected), Counter(expected) - groups)
    assert totals["patches"] >= 15_304, totals
    assert not errors and not totals["bad cuts"], (len(errors), errors[:5])


if __name__ == "__main__":
    audit()
