"""Inspect the finished rooms and animated surfaces in a reopened Blender file."""

import sys
from collections import Counter
from itertools import combinations, product
from math import isclose
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

checks = Path(__file__).resolve().parent
sys.path[:0] = [str(checks), str(checks.parent)]
from check_grounds import Placement
from finishes import FAMILIES, METAL
from water import FPS


def check_contacts():
    """Compare each shoe or mount to an adjacent exposed patch of its support."""
    scene = bpy.context.scene
    graph = bpy.context.evaluated_depsgraph_get()
    issues = []
    tested = 0

    def probe(tag, count, xs, ys, *, ceiling=False, mounting=None, inset=0.09):
        nonlocal tested
        objects = [o for o in scene.objects if o.type == "MESH" and o.name.startswith(tag)]
        assert len(objects) == count, (tag, len(objects))
        direction = Vector((0, 0, 1 if ceiling else -1))
        for obj in objects:
            for x, y in product(xs, ys):
                tested += 1
                local = Vector((x, y, 0))
                found, foot, _, _ = obj.ray_cast(local + direction * 0.09, -direction, distance=0.14)
                assert found, (obj.name, x, y)
                if mounting:
                    # Probe the bolted plates directly, ignoring decorative meadow blades.
                    start = mounting.matrix_world.inverted() @ (obj.matrix_world @ local)
                    hit, point, _, _ = mounting.ray_cast(start - direction * 0.025, direction, distance=0.04)
                    assert hit, (obj.name, x, y)
                    surface = mounting.matrix_world @ point
                    hit, base, _, _ = mounting.ray_cast(start + direction * 0.025, -direction, distance=0.04)
                    assert hit and abs((mounting.matrix_world @ base).z) < 0.0001, (obj.name, x, y)
                else:
                    # Sample just inside the frame, clear of the foot or mounting plate.
                    local.x *= 1 - inset / abs(x)
                    start = obj.matrix_world @ local + direction * (0.0001 if ceiling else -0.025)
                    hit, surface, _, _, other, _ = scene.ray_cast(graph, start, direction, distance=0.12)
                    assert hit and other != obj, (obj.name, x, y, other)
                gap = direction.z * (surface.z - (obj.matrix_world @ foot).z)
                # The stock 8 mm brackets recess up to 3 mm into the ceiling.
                recess = 0.0031 if ceiling else 0.0011
                if not -recess <= gap <= 0.0003:
                    issues.append((obj.name, x, y, round(gap * 1000, 2)))

    probe("Infield • adjustable hurdle", 33, (-0.55, 0.55), (-0.15, 0.48))
    probe("Slat bench", 40, (-0.826, 0.826), (-0.179, 0.179))
    plates = scene.objects.get("Oak slats   /   reading garden anchor plates")
    probe("Oak slats   /   reading bench", 12, (-0.835, 0.835), (-0.15, 0.15), mounting=plates)
    for tag, count in (("Stop bench", 4), ("Reading bench", 4), ("Lane bench", 10)):
        probe(tag, count, (-0.886, 0.886), (-0.221, 0.221))
    probe("Town   /   Sidewalk Sign", 11, (-0.291, 0.291), (0,))
    probe("Salon   /   four-seat window booth", 6, (-0.471, 0.471), (0,), inset=0.25)
    # The velvet chairs share the same shoes. Probe exposed support just
    # beyond the collar on either side to avoid narrow timber plank joints.
    chairs = [o for o in scene.objects if o.name.startswith("Ash chair   /   buttoned velvet")]
    assert len(chairs) == 124
    for obj in chairs:
        for x, y in product((-0.205, 0.205), (-0.216, 0.216)):
            tested += 1
            hit, foot, _, _ = obj.ray_cast((x, y, -0.04), (0, 0, 1), distance=0.06)
            assert hit
            surfaces = []
            for dx, dy in ((0.021, 0), (-0.021, 0), (0, 0.021), (0, -0.021)):
                start = obj.matrix_world @ Vector((x + dx, y + dy, 0.01))
                hit, point, _, _, support, _ = scene.ray_cast(graph, start, (0, 0, -1), distance=0.02)
                if hit and support != obj:
                    surfaces.append(point.z)
            assert surfaces and abs(max(surfaces) - (obj.matrix_world @ foot).z) < 0.0001, (obj.name, x, y)
    probe("Strip light", 75, (-0.51, 0.51), (0,), ceiling=True)
    # Pan and shelf belong to the same mesh. Probe the shelf between pans
    # and compare it with the lowest corner of each pan in local space.
    easels = [obj for obj in scene.objects if obj.name.startswith("Easel and paint pans")]
    assert len(easels) == 4
    for obj in easels:
        for j in range(6):
            x = (j - 3) * 0.114
            tested += 1
            pan = [
                v.co.z for v in obj.data.vertices
                if abs(v.co.x - x) < 0.045 and abs(v.co.y + 0.211) < 0.032 and v.co.z > 0.74
            ]
            hit, shelf, _, _ = obj.ray_cast((x + 0.05, -0.211, 0.76), (0, 0, -1), distance=0.03)
            assert hit and pan, (obj.name, j)
            gap = min(pan) - shelf.z
            if abs(gap) > 0.0003:
                issues.append((obj.name, j, round(gap * 1000, 2)))
    assert not issues, (len(issues), "contact gaps (mm)", issues[:10])
    print(f"Checked {tested} contacts on hurdles, benches, booths, salon chairs, signs, strip lights and paint pans.")


def sports_mounts():
    """Measure both sides of the gallery joints and check the field equipment."""
    from queries.mitres import scan

    def group(prefix, count):
        items = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name.startswith(prefix)]
        assert len(items) == count, (prefix, len(items))
        return items

    def surface(obj, origin, direction, length):
        hit, point, _, _ = obj.ray_cast(origin, direction, distance=length)
        assert hit, (obj.name, origin, direction)
        return point

    # Keep linked placements in the scan. A single prototype cannot expose
    # the perpendicular windbreak joints at the four corners of the field.
    boards = group("Basketball • backboards", 2)
    winches = group("Tennis • net tensioners", 2)
    goals = group("East goal   /", 1) + group("West goal   /", 1)
    equipment = (
        boards
        + winches
        + goals
        + group("Tennis • regulation doubles", 2)
        + group("Tensioned net   /   ball-stop", 33)
        + group("Scoreboard", 2)
        + group("Bench shelter", 2)
        + group("Bench • oiled slats", 40)
    )
    hits = list(scan(equipment))
    assert not hits, (len(hits), "overlapping sports triangles", hits[:5])

    (gallery,) = group("Gymnasium • locker runs", 1)
    for board in boards:
        relative = gallery.matrix_world.inverted() @ board.matrix_world
        for x, y, side in product((-12.271, 12.271), (-0.68, 0.68), (-1, 1)):
            # Start inside the timber for the plate, outside for the soffit or tread.
            plate = surface(board, (x, y, 3.62), (0, 0, side), 0.14)
            origin = relative @ Vector((x, y, 3.62 + 0.19 * side))
            beam = surface(gallery, origin, (0, 0, -side), 0.12)
            gap = (relative @ plate - beam).length
            assert gap < 0.0003, (board.name, x, y, side, gap)

    for winch in winches:
        for y in (-6.395, 6.395):
            # Sample 20 mm above each axle to miss the swinging crank.
            axle = surface(winch, (-0.22, y, 0.91), (1, 0, 0), 0.07)
            collar = surface(winch, (0.1, y, 0.91), (-1, 0, 0), 0.05)
            assert abs(collar.x - axle.x - 0.235) < 0.0003, (winch.name, y, axle, collar)

    for goal in goals:
        for side in (-1, 1):
            post = surface(goal, (0, 0, 1.4), (0, side, 0), 3.68)
            assert abs(post.y * side - 3.66) < 0.0003, (goal.name, post)
        bar = surface(goal, (0, 0, 2.4), (0, 0, 1), 0.1)
        assert abs(bar.z - 2.475) < 0.0003, (goal.name, bar)
    print("Verified 16 gallery plates, 4 net winches and both goal mouths")


def tower_contacts():
    """Keep the pole contacts exact and the tilted enclosure above head height."""
    from queries.mitres import scan

    def low_faces(mesh):
        return Counter(
            tuple(mesh.vertices[i].co[:] for i in p.vertices)
            for p in mesh.polygons
            if p.area >= 0.04 and min(mesh.vertices[i].co.z for i in p.vertices) < 3.1
        )

    scene = bpy.context.scene
    poles = [o for o in scene.objects if o.name.startswith("Floodlights • 3 by 7 reflectors")]
    assert len(poles) == 15 and len({o.data for o in poles}) == 1
    pole = poles[0]
    graph = bpy.context.evaluated_depsgraph_get()
    detail = pole.evaluated_get(graph)
    lamps = [p for p in detail.data.polygons
             if detail.data.materials[p.material_index].name.endswith("Stadium reflectors")]
    assert len(lamps) == 21, (pole.name, len(lamps))
    assert 0 < len(pole.data.loop_triangles) <= 250
    contacts = low_faces(pole.data)
    assert contacts and contacts == low_faces(detail.data), pole.name
    box = [p for p in pole.data.polygons if p.area > 1.5 and p.center.z > 18]
    assert len(box) == 6
    for p in box:
        assert min(pole.data.vertices[i].co.z for i in p.vertices) > 18
        for face in lamps:
            for i in face.vertices:
                assert (detail.data.vertices[i].co - p.center).dot(p.normal) <= 0.0001, (face.index, i)
    assert not list(scan([detail]))
    print("Verified 15 shared mast shells, 21 lenses and the plinth, taper and collar contacts.")


def entrance_fittings():
    """Inspect the return at both half-landings and the north dial spindle."""
    from queries.mitres import scan

    objects = bpy.context.scene.objects
    graph = bpy.context.evaluated_depsgraph_get()
    stairs = objects["Dogleg stair   /   maple treads and turned rails"]
    rails = []
    for suffix in ("", ".001"):
        rail = objects["Main stairs   /   panelled landings and rake mouldings" + suffix]
        # Each curved rail is now swept in one piece with its straight runs.
        # Keep the probe in landing coordinates for both linked placements.
        start = stairs.matrix_world.inverted() @ rail.matrix_world @ Vector((0, 126.4, 3.275))
        hit, p, _, _ = stairs.evaluated_get(graph).ray_cast(start, (0, -1, 0), distance=0.3)
        assert hit and 126.2 < p.y < 126.22, (stairs.name, p)
        hit, p, _, _ = rail.evaluated_get(graph).ray_cast((0, 126.4, 3.12), (0, -1, 0), distance=0.3)
        assert hit and 126.148 < p.y < 126.158, (rail.name, p)
        rails.append(rail)
    # A flute embedded behind its picket shares its rear plane with the
    # structural member. Include the two placements in the same scan.
    joints = [pair for pair in scan([stairs, *rails]) if pair[0] != pair[2]]
    assert not joints, joints[:4]
    bell = objects["Bell   /   gudgeons, suspension ears, oak wheel and rope"]
    hit, p, _, _ = bell.evaluated_get(graph).ray_cast((0, 5.6, 22.39), (0, -1, 0), distance=0.4)
    assert hit and abs(p.y - 5.347) < 0.0001, (bell.name, p)
    case = [objects["1A   /   " + name] for name in (
        "Quartered walnut prize cabinet", "Inset cabinet glazing and fittings", "Trophies, ribbons and photograph"
    )]
    assert not list(scan(case))
    assert not list(scan([objects["Map surround   /   framed mahogany"]]))
    print("Verified both rising rail returns, the clock spindle, directory and glazed case.")


def dining_seats():
    """Probe the local sit markers used by furniture_index.gd, including linked copies."""
    seats = [
        ("Seat   /   curved ash, rose cushion", 136, (0,), -0.024, 0.486),
        ("Ash chair   /   buttoned velvet", 124, (0,), -0.021, 0.506),
        ("Salon   /   four-seat window booth", 6, (-0.409, 0.409), 0.663, 0.49),
    ]
    graph = bpy.context.evaluated_depsgraph_get()
    tested = 0
    for name, count, xs, y, z in seats:
        hosts = [
            obj for obj in bpy.context.scene.objects
            if obj.type == "MESH" and obj.data.name.startswith(name)
        ]
        assert len(hosts) == count, (name, len(hosts))
        for obj, x in product(hosts, xs):
            mesh = obj.evaluated_get(graph)
            hit, point, normal, face = mesh.ray_cast((x, y, z + 0.05), (0, 0, -1), distance=0.1)
            assert hit and abs(point.z - z) < 0.0011 and normal.z > 0.999, (obj.name, x, point, normal)
            # Preserve a single broad top cap at the exported collision area cutoff.
            threshold = 0.04 if max(obj.dimensions) < 3 else 0.15
            assert mesh.data.polygons[face].area >= threshold, (obj.name, face)
            tested += 1
    print(f"Checked {tested} seat heights and support faces in the dining lodges.")


def dining_service():
    """Keep the broad contact discs, with no duplicated caps inside a stack."""
    scene = bpy.context.scene
    for name, count, heights in (
        ("Table   /   round maple", 26, [0, 0.702, 0.773]),
        ("Setting   /   porcelain & folded linen", 26, [0, 0.018]),
        ("Pendant   /   brass crown", 20, [3.028]),
    ):
        hosts = [o for o in scene.objects if o.type == "MESH" and o.name.startswith(name)]
        assert len(hosts) == count, (name, len(hosts))
        for mesh in {o.data for o in hosts}:
            caps = sorted(round(p.center.z, 4) for p in mesh.polygons if p.area >= 0.04)
            assert caps == heights, (mesh.name, caps)

    island = scene.objects["Refectory   /   service islands and counters"]
    # Check the join between the opal and wood at each pendant. Above the
    # diffuser the stem must meet its cup beneath the tie beam.
    for i, side in product(range(7), (-1, 1)):
        x, y = -51 + side * 2.28, 53.11 + i * 3.77
        for z in (3.1479, 3.1481, 4.01):
            hit, point, _, _ = island.ray_cast((x + 0.4, y, z), (-1, 0, 0), distance=0.39)
            radius = 0.374 if z < 4 else 0.02
            assert hit and abs(point.x - x - radius) < 0.001, (island.name, x, y, z, point)
    print("Checked 26 round tables with settings and 34 dining pendants.")


def furniture():
    graph = bpy.context.evaluated_depsgraph_get()
    placed = [
        Placement(i)
        for i in graph.object_instances
        if i.object.type == "MESH" and not i.object.hide_render
    ]
    issues = []
    tested = 0
    narrow = 0

    def select(label):
        group = [p for p in placed if label in p.obj.name]
        assert group, label
        return group

    def separate(label, *others):
        nonlocal tested, narrow
        group = select(label)
        if others:
            pairs = product(group, [p for k in others for p in select(k)])
        else:
            assert len(group) > 1, label
            pairs = combinations(group, 2)
        for a, b in pairs:
            tested += 1
            if any(
                x1 < y0 or y1 < x0 for (x0, x1), (y0, y1) in zip(a.bounds, b.bounds)
            ):
                continue
            narrow += 1
            if a.bvh.overlap(b.bvh):
                issues.append((a.obj.name, b.obj.name))

    separate(
        "Stacks   /   orange step",
        "Stacks   /   double bay",
        "Bindings   /   shelf pair",
    )
    separate("Apple green locker bank", "Quartered walnut prize cabinet")
    separate("Exercise books", "Writing desk")
    separate("retractable screen", "bedside locker", "head rails and pinboard")
    separate("glass linen cupboard", "gathered white curtains")
    separate("Media   /   workstation", "Studio desk")
    separate("Staff desk accessories", "Visitor records", "Desk lamp")
    separate("Visitor records", "Desk lamp")
    separate(
        "Notepad and pencils",
        "Monitor, leads and keyboard",
        "Folded lamp",
        "Mixing console",
    )
    separate(
        "Reading light", "Stage velour", "Praxis   /   stage", "Projection   /   pacing"
    )
    separate("Preparation drawers", "Refrigerator")
    separate("Ficus   /   glazed stoneware", "Drapery   /   gathered voile")
    separate("Back issues", "Settee   /   chenille")
    separate("Store   /   gondola", "Store   /   selection of the week")
    for name in (
        "Record drawers",
        "Reference shelf",
        "Restoration desk",
        "Under-counter storage",
        "Store   /   gondola",
        "Sound   /   acoustic strips",
        "Wash suite   /   screened stall",
        "Bound periodicals",
    ):
        separate(name)
    print(
        f"Room fittings: {tested} candidate placement pairs, {narrow} triangle tests, {len(issues)} contacts"
    )
    assert not issues, issues[:12]


def materials():
    counts = Counter()
    water = {}
    for m in bpy.data.materials:
        kind = m.get("surface_family")
        mode = m.get("water_profile")
        if not (kind or mode):
            continue
        bsdf = m.node_tree.nodes["Principled BSDF"].inputs
        group = bsdf["Normal"].links[0].from_node
        assert bsdf["Roughness"].links[0].from_node == group, m.name
        if kind:
            assert group.node_tree.name == FAMILIES[kind], m.name
            assert bsdf["Base Color"].links[0].from_node == group, m.name
            assert group.inputs["Depth"].default_value > 0, m.name
            if kind == METAL:
                assert bsdf["Tangent"].is_linked, m.name
            counts[kind] += 1
        if mode:
            assert bsdf["Metallic"].default_value == 0, m.name
            assert bsdf["Transmission Weight"].default_value > 0, m.name
            assert isclose(bsdf["IOR"].default_value, 1.333, abs_tol=1e-6), m.name
            water[mode] = group.inputs["Seconds"]
    assert counts.keys() == FAMILIES.keys(), counts
    assert set(water) == {1, 2, 3, 4, 5}, water
    print(
        f"{sum(counts.values())} detailed finishes in {len(counts)} families, {len(water)} water profiles"
    )
    return water


def positions(obj, graph):
    mesh = obj.evaluated_get(graph).data
    values = np.empty(len(mesh.vertices) * 3, np.float32)
    mesh.vertices.foreach_get("co", values)
    assert np.isfinite(values).all(), obj.name
    return values.reshape(-1, 3)


def playback(water):
    scene = bpy.context.scene
    assert scene.render.fps / scene.render.fps_base == FPS
    moving = {
        o: o["Water cycle (frames)"]
        for o in scene.objects
        if "Water cycle (frames)" in o
    }
    assert sorted(moving.values()) == [12, 36, 36, 36]
    graph = bpy.context.evaluated_depsgraph_get()
    original = scene.frame_current
    try:
        for i, name in enumerate(("spillway", "cascade", "pond-flow", "lane-flow")):
            marker = scene.timeline_markers[name]
            start = 265 + 96 * i
            assert marker.frame == start and scene.frame_end >= start + 95
            for f in (start, start + 95):
                scene.frame_set(f)
                assert scene.camera == marker.camera, name
                for t in water.values():
                    assert isclose(t.default_value, (f - 1) / FPS, abs_tol=1e-5), (
                        name,
                        t.default_value,
                    )
        scene.frame_set(265)
        basis = {obj: positions(obj, graph) for obj in moving}
        for dt in range(1, max(moving.values()) + 1):
            scene.frame_set(265 + dt)
            for obj, period in moving.items():
                distance = np.linalg.norm(
                    positions(obj, graph) - basis[obj], axis=1
                ).max()
                assert (distance < 0.00001) == (dt % period == 0), (
                    obj.name,
                    dt,
                    distance,
                )
        print(
            f"Verified all 36 frames for {sum(len(a) for a in basis.values())} vertices and four camera holds"
        )
    finally:
        scene.frame_set(original)


if __name__ == "__main__":
    check_contacts()
    sports_mounts()
    tower_contacts()
    entrance_fittings()
    dining_seats()
    dining_service()
    furniture()
    playback(materials())
