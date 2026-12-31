"""Inspect teaching-room furniture in a reopened Blender scene.

The conservative floor-plan boxes may overlap for a pupil's own sliding
chair. Test the knee clearance on those pairs separately.
"""

from collections import Counter
from itertools import combinations, product

import bpy
from mathutils import Matrix, Vector


def bounds(o):
    points = [o.matrix_world @ Vector(v) for v in o.bound_box]
    return tuple((min(v[k] for v in points), max(v[k] for v in points)) for k in range(3))


def group(items, tag):
    return [obj for obj in items if tag in obj.name]


def count(items, tag, n):
    found = group(items, tag)
    assert len(found) == n, (tag, len(found), n)
    return found


def check_height(obj, x, y, start, expected):
    """Probe a local contact with sub-millimetre precision after modifiers."""
    direction = 1 if start < expected else -1
    hit, point, _, _ = obj.ray_cast((x, y, start), (0, 0, direction), distance=0.1)
    assert hit and abs(point.z - expected) < 0.0001, (obj.name, x, y, expected, point.z if hit else None)


def check_supports(objects):
    graph = bpy.context.evaluated_depsgraph_get()
    for table in count(objects, "Study table   /   pegged", 32):
        desk = table.evaluated_get(graph)
        for s, t in product((-1, 1), repeat=2):
            check_height(desk, s * 1.743, t * 0.582, -0.08, 0)
            check_height(desk, s * 1.788, t * 0.61, 0.846, 0.788)
    for side, number in product(("East", "West"), range(1, 5)):
        house = bpy.data.collections[f"{side} {number}   /   Rooms and grounds"].all_objects
        roof = count(house, "Seamed roofs", 1)[0].evaluated_get(graph)
        entry = count(house, "Entrance, balconies", 1)[0].evaluated_get(graph)
        assert roof.matrix_world == entry.matrix_world
        for obj, s, z in product((roof, entry), (-1, 1), (3.255, 3.305)):
            check_height(obj, s * 2.293, -2.65, 3.28, z)
    print("Checked 128 study table feet and corners, 16 canopy bearing plates.")


def check_panel_contacts(objects):
    """Reopen the actual modifier stacks and compare contacts in local space."""
    graph = bpy.context.evaluated_depsgraph_get()
    desks = count(objects, "Writing desk", 360)
    cases = count(objects, "Stacks   /   double bay", 111)
    for models, budget in ((desks, 116), (cases, 136)):
        assert len({obj.data for obj in models}) == 1
        proxy = models[0].data
        art = proxy["display_mesh"]
        assert len(proxy.loop_triangles) <= budget
        assert all(p.area >= 0.04 for p in proxy.polygons)
        for obj in models:
            assert len(obj.evaluated_get(graph).data.loop_triangles) == len(art.loop_triangles), obj.name
        caps = {round(p.center.z, 4) for p in proxy.polygons if abs(p.normal.z) > 0.999}
        if models is cases:
            assert {0, 0.0785, 0.1075, 2.237, 2.331} <= caps
            continue
        assert caps == {0.578, 0.594, 0.703, 0.7515}
        source = [p for p in art.polygons if p.area >= 0.04]
        assert len(source) == len(proxy.polygons) == 12
        for orig, face in zip(source, proxy.polygons, strict=True):
            assert orig.normal.dot(face.normal) > 0.99999
            a = [art.vertices[i].co[:] for i in orig.vertices]
            b = [proxy.vertices[i].co[:] for i in face.vertices]
            for u, v in zip(zip(*a), zip(*b), strict=True):
                assert abs(min(u) - min(v)) < 1e-6 and abs(max(u) - max(v)) < 1e-6
            if abs(orig.normal.y) > 0.99:
                if orig.center.y * orig.normal.y < 0:
                    assert a == b  # Full scallop on the seated side.
                else:
                    assert len(b) == 17 and set(b) <= set(a)
            else:
                assert len(b) == 8
    print("Checked worktop, apron, book well and knee profiles on 360 desks and 111 linked cases.")


def check_fixture_contacts(objects):
    """Compare the saved outlines to both sides of each retained contact."""
    def offset(points, rim):
        def distance(p, a, b):
            edge = b - a
            t = (p - a).dot(edge) / edge.length_squared
            return (p - a.lerp(b, max(0, min(1, t)))).length

        edges = list(zip(rim, rim[1:] + rim[:1], strict=True))
        return max(min(distance(p, a, b) for a, b in edges) for p in points)

    groups = {"fittings": 1435, "pictures": 88, "asphalt": 1, "Covers": 216}
    count = Counter()
    seen = set()
    peak = 0
    for obj in objects:
        if obj.type != "MESH" or not obj.modifiers:
            continue
        label = obj.modifiers[0].name
        if label not in groups:
            continue
        count[label] += 1
        proxy = obj.data
        if proxy in seen:
            continue
        seen.add(proxy)
        art = proxy["display_mesh"]
        source = [p for p in art.polygons if p.area >= 0.04]
        if label == "Covers":
            # An exercise book has two cover boards. Keep the outside
            # planes of the stack and discard only the inner sheets.
            boards = [p for p in source if len(p.vertices) == 12]
            source = [p for i, p in enumerate(boards) if i % 4 in (0, 3)]
            assert all(abs(p.normal.z - (-1) ** (i + 1)) < 1e-5 for i, p in enumerate(source))
        elif label == "asphalt":
            source = [p for p in art.polygons if art.materials[p.material_index].name == "Town   /   Asphalt"]
        elif label == "pictures":
            source = [p for p in source if p.center.y >= 0 or p.normal.y <= 0.99]
        assert len(source) == len(proxy.polygons) > 0, obj.name
        for a, b in zip(source, proxy.polygons, strict=True):
            for limit in (0.04, 0.15):
                assert (a.area >= limit) == (b.area >= limit), (obj.name, a.area, b.area)
            assert a.normal.dot(b.normal) > 0.99999, (obj.name, a.index)
            x = [art.vertices[i].co for i in a.vertices]
            y = [proxy.vertices[i].co for i in b.vertices]
            if x != y:
                assert label != "asphalt"
                assert all(abs((v - x[0]).dot(a.normal)) < 1e-5 for v in y), obj.name
                error = max(offset(x, y), offset(y, x))
                assert error <= (0.002 if label == "pictures" else 0.003), (obj.name, error)
                peak = max(peak, error)
    assert count == groups, count
    print(f"Checked {sum(count.values())} fixtures, {len(seen)} shells, peak vertex error {peak * 1000:.3f} mm.")


def check_bindings(objects):
    # Compare the complete printed masters after reopening, and ensure
    # the proxy retains every outside face of isolated and leaning books.
    shelves = count(objects, "Bindings   /   shelf pair", 666)
    graph = bpy.context.evaluated_depsgraph_get()
    copies = Counter(o.data for o in shelves)
    assert len(copies) == 14
    contacts = 0
    for mesh, n in copies.items():
        sample = next(o for o in shelves if o.data == mesh)
        printed = sample.evaluated_get(graph).data
        assert len(printed.vertices) > 4000
        assert all(p.area >= 0.04 for p in mesh.polygons)
        contacts += len(mesh.loop_triangles) * n

        def corners(data, p):
            return tuple(data.vertices[i].co[:] for i in p.vertices)

        solid = {corners(mesh, p) for p in mesh.polygons}
        outside = set()
        sides = []
        for face in printed.polygons:
            if face.area < 0.04:
                continue
            if abs(face.normal.z) > 0.9:
                outside.add(corners(printed, face))
            elif printed.materials[face.material_index].name.startswith("Bindings"):
                sides.append(face)
        for p in sides[1::4] + sides[2::4]:
            point = corners(printed, p)
            if point not in solid:
                assert abs(p.normal.z) < 1e-5
                assert any(
                    abs(q.normal.z) < 1e-5 and p.normal.x * q.normal.x < 0
                    and abs(q.center.x - p.center.x - p.normal.x * 0.0014) < 1e-5
                    and abs(q.center.z - p.center.z) < 0.1
                    and p.center.z - q.center.z < 0.002
                    and q.center.y - p.center.y < 0.002
                    for q in sides
                ), (sample.name, p.index)
            else:
                outside.add(point)
        assert solid == outside
    print(f"Checked 14 print masters and {contacts} collision triangles across 666 shelf pairs")
    assert contacts <= 65000


def check_headboards(objects):
    graph = bpy.context.evaluated_depsgraph_get()
    for tag, copies, centers, y in (
        ("Single   /   Botany", 160, (1.603,), 0.468),
        ("Single   /   Art", 160, (-1.603,), 0.468),
        ("Twin   /   gallery rooms", 88, (-1.681, 1.681), 0.417),
    ):
        rooms = count(objects, tag, copies)
        assert len({o.data for o in rooms}) == 1, (tag, "expected a linked room mesh")
        room = rooms[0].evaluated_get(graph)
        for center, i in product(centers, range(-2, 3)):
            x = center + i * 0.169
            # First locate the picket. From inside it the ray should hit
            # the underside of the bow before the picket's own upper cap.
            hit, _, _, _ = room.ray_cast((x, y - 0.04, 1.02), (0, 1, 0), distance=0.04)
            assert hit, (tag, "missing picket", x)
            hit, at, normal, _ = room.ray_cast((x, y, 1.02), (0, 0, 1), distance=0.19)
            assert hit and normal.z < -0.8, (tag, "unseated picket", x, at.z)
    print("Checked 3 linked room meshes covering 496 headboards.")


def check_awards(items):
    graph = bpy.context.evaluated_depsgraph_get()
    cabinet = count(items, "Quartered walnut prize cabinet", 1)[0].evaluated_get(graph)
    awards = count(items, "Trophies, ribbons", 1)[0].evaluated_get(graph)
    assert cabinet.matrix_world == awards.matrix_world
    for x, y, z in (
        (3.052, -0.346, 1.600),
        (4.594, -0.380, 1.600),
        (3.495, -0.372, 1.600),
        (3.341, -0.308, 0.713),
        (4.218, -0.281, 0.713),
    ):
        check_height(cabinet, x, y, z + 0.045, z)
        check_height(awards, x, y, z - 0.045, z)


def check_room(code):
    items = bpy.data.collections["Classroom " + code].objects
    check_awards(items)
    is_seminar = code in ("2B", "2D")
    base = 0.12 + (int(code[0]) - 1) * 4.55
    for tag in (
        "Teacher desk",
        "Oak frame, slate and chalk rail",
        "Chalkboard and tray",
        "Classroom clock",
        "Apple green locker bank",
    ):
        count(items, tag, 1)
    count(items, "School circular", 4)
    count(items, "tied curtain", 12)
    count(items, "Study table", 4 if is_seminar else 0)
    count(items, "Reader’s chair", 24 if is_seminar else 0)
    n = 0 if is_seminar else 36
    desks = count(items, "Writing desk", n)
    chairs = count(items, "Bentwood chair", n)
    for models in (desks, chairs):
        assert {o["seat"] for o in models} == {f"{code} · {j + 1:02}" for j in range(n)}
    for tag in ("Stationery", "Satchel", "Geometry notes", "Exercise books", "Attendance book"):
        for obj in group(items, tag):
            assert obj.parent and obj.parent.name in items and "desk" in obj.parent.name, obj.name
    furniture = {obj: bounds(obj) for obj in desks + chairs}
    for obj, box in furniture.items():
        assert abs(box[2][0] - base) < 0.0001, (obj.name, box[2])
    for a, b in combinations(furniture, 2):
        if a["seat"] == b["seat"]:
            assert a in desks and b in chairs
            assert abs(furniture[a][2][1] - base - a["worktop_height"]) < 0.0001, a.name
            delta = a.matrix_world.inverted() @ b.matrix_world.translation
            assert -0.67 < delta.x < -0.37 and abs(delta.y) < 0.061, (a.name, tuple(delta))
            # Chair glides and seat fit between the two desk supports.
            for corner in b.bound_box:
                position = a.matrix_world.inverted() @ b.matrix_world @ Vector(corner)
                assert abs(position.y) < 0.35, b.name
            continue
        assert any(u[1] <= v[0] or v[1] <= u[0] for u, v in zip(furniture[a], furniture[b])), (
            a.name,
            b.name,
        )


def check_landmarks(objects):
    """Probe all six keyboards and cushions after the trim has been added."""
    graph = bpy.context.evaluated_depsgraph_get()
    for tag, copies, pitch, front, top in (
        ("Grand piano   /   88 keys and score", 2, 0.0267, -0.90, 0.7855),
        ("Upright piano", 3, 0.0254, -0.33, 0.7515),
        ("Rehearsal • upright piano", 1, 0.02355, -0.33, 0.7775),
    ):
        for obj in count(objects, tag, copies):
            piano = obj.evaluated_get(graph)
            for i in range(52):
                check_height(piano, (i - 25.5) * pitch, front, top + 0.04, top)
    for tag, copies, y, top in (
        ("Keyboard bench", 2, 0, 0.539),
        ("Upright piano", 3, -0.781, 0.511),
        ("Rehearsal • upright piano", 1, -0.876, 0.54),
    ):
        for obj in count(objects, tag, copies):
            check_height(obj.evaluated_get(graph), 0, y, top + 0.04, top)
    # Drawing uses a fixed sideways stance. A deeper shelf can block the
    # capsule there even when every contact on the canvas is unchanged.
    for easel in count(objects, "Easel   /   ", 9):
        lip = min(v.co.y for v in easel.data.vertices if 0.775 <= v.co.z <= 0.856)
        assert abs(lip + 0.187) < 0.0001, (easel.name, lip)
    print("Checked 312 white keys, 6 piano seats and 9 easel trays.")


def check_choir_stands(objects):
    """Probe both pages beside the spine and locate the pivot behind them."""
    graph = bpy.context.evaluated_depsgraph_get()
    stands = count(objects, "Vocal ensemble • reading stand", 27) + count(objects, "Vocal ensemble • conductor", 1)
    tilt = Matrix.Rotation(-0.334, 3, "X")
    origin = Vector((0, 0.152, 1.174))
    normal = tilt @ Vector((0, 1, 0))
    for obj in stands:
        stand = obj.evaluated_get(graph)
        for x, z in product((-0.012, -0.006, 0.006, 0.012), (-0.105, -0.075, -0.055, -0.035, 0.0)):
            start = origin + tilt @ Vector((x, -0.27, z))
            hit, point, _, _ = stand.ray_cast(start, normal, distance=0.3)
            # The first surface should be either ink or paper.
            depth = normal.dot(point - origin)
            assert hit and 0.012 <= depth <= 0.0146, (obj.name, x, z, depth)
        hit, point, _, _ = stand.ray_cast((0, 0.29, 1.086), (0, -1, 0), distance=0.1)
        assert hit and 0.231 <= point.y <= 0.233, (obj.name, "rear hinge", point.y)
    print("Checked 560 sight lines and 28 rear hinges on the choir stands.")


def check_reading_room(objects):
    graph = bpy.context.evaluated_depsgraph_get()
    # Keep one rectangular load face on each side of each shelf. A single
    # many-sided cap would bring its rounded ends back into the collision mesh.
    case = count(objects, "Stacks   /   double bay", 111)[0]
    panels = [p for p in case.data.polygons if 0.36 < p.area < 0.37 and abs(p.normal.z) > 0.999]
    assert len(panels) == 28 and all(len(p.vertices) == 4 for p in panels), case.name
    for row, side in product(range(7), (-1, 1)):
        z = 0.138 + 0.354 * row
        check_height(case.evaluated_get(graph), side * 0.556, -0.066, z + 0.05, z)
    # From within the cushion the first horizontal surface must be the seat,
    # without a hidden disc behind either lip of the welt.
    chair = count(objects, "Reader’s chair", 192)[0].evaluated_get(graph)
    check_height(chair, 0, 0, 0.45, 0.489)
    # The same design also appears under Reading light and Reception lamp.
    lamps = [o for o in objects if o.data.name == "Desk lamp"]
    assert len(lamps) == 34, len(lamps)
    lamp = lamps[0].evaluated_get(graph)
    assert 0 < len(lamp.data.loop_triangles) <= 1500, lamp.name
    check_height(lamp, 0, 0, -0.04, 0)
    check_height(lamp, 0.044, -0.088, 0.08, 0.06)
    check_height(lamp, 0.113, 0, 0.35, 0.378)
    print("Checked the shelf load faces, cushion interior and desk lamp switch and diffuser.")


def check_hall_fittings(objects):
    graph = bpy.context.evaluated_depsgraph_get()
    for obj in count(objects, "Locker escutcheons and hinges", 12):
        pulls = obj.evaluated_get(graph)
        for i, z in product(range(16), (0.398, 1.012)):
            x = -3.668 + 6.439 * (i + 0.5) / 16 - 0.046
            # From the door skin to the inner edge, then from the aisle back.
            for y, direction, target in ((-0.511, -1, -0.538), (-0.58, 1, -0.55)):
                hit, p, _, _ = pulls.ray_cast((x, y, z), (0, direction, 0), distance=0.06)
                assert hit and abs(p.y - target) < 0.0001, (obj.name, i, z, p)
    for obj in count(objects, "Main stairs   /   panelled landings", 2):
        inlays = obj.evaluated_get(graph)
        for i, side, offset in product(range(13), (-1, 1), (0.135, 0.168)):
            y = 121.67 + i * 0.34 if side > 0 else 125.75 - i * 0.34
            z = (0 if side > 0 else 2.275) + (i + 1) * 0.175
            check_height(inlays, -side * 1.348, y - side * offset, z + 0.02, z + 0.0012)
    guard = count(objects, "Dogleg stair   /   maple treads", 1)[0].evaluated_get(graph)
    for i, z in product(range(15), (9.23, 10.184)):
        hit, p, _, _ = guard.ray_cast((-2.674 + 0.185 * i, 121.35, z), (0, 1, 0), distance=0.16)
        assert hit and abs(p.y - 121.454) < 0.0001, ("gallery socket", i, z, p)
    cooler = count(objects, "Equipment   /   cooler", 1)[0].evaluated_get(graph)
    floor = count(objects, "Trainer   /   parquet diamonds", 1)[0].evaluated_get(graph)
    relative = floor.matrix_world.inverted() @ cooler.matrix_world
    for x, y in product((-0.16, 0.16), (-0.15, 0.096)):
        check_height(cooler, x, y, -0.03, 0.007)
        contact = relative @ Vector((x, y, 0.007))
        check_height(floor, contact.x, contact.y, contact.z + 0.04, contact.z)
    print("Checked 384 locker pulls, 104 brass strips, 30 guard sockets and four pads on the patterned floor.")


def check_prop_budget(objects):
    graph = bpy.context.evaluated_depsgraph_get()
    for tag, copies, limit in (
        ("Chalk and strapped brushes", 12, 21000),
        ("Apple green locker bank", 12, 4000),
        ("Rehearsal   /   score on stand", 9, 1100),
        ("Tea kitchen   /   hob", 32, 22500),
        ("Laundry   /   four drums", 32, 13500),
        ("Garden   /   benches, stone borders", 8, 85000),
        ("Stacks   /   double bay", 111, 6100),
        ("Study table   /   pegged", 32, 4800),
        ("Reader’s chair", 192, 3900),
        ("Locker escutcheons and hinges", 12, 8100),
        ("Trophies, ribbons", 12, 25000),
    ):
        models = count(objects, tag, copies)
        assert len({o.data for o in models}) == 1, (tag, "expected linked instances")
        for obj in models:
            triangles = len(obj.evaluated_get(graph).data.loop_triangles)
            assert 0 < triangles <= limit, (obj.name, triangles, limit)
        if tag.startswith("Garden"):
            mesh = models[0].evaluated_get(graph).data
            leaves = {i for i, mat in enumerate(mesh.materials) if mat.name.startswith("Dorm   •   aralia")}
            # The pots and benches are one mesh. Preserve the wind-tagged
            # leaves even when simplifying a bevel elsewhere in this batch.
            active = sum(t.material_index in leaves for t in mesh.loop_triangles)
            assert active == 4896, (tag, "aralia triangles", active)
        print(f"{tag}: {copies} × {triangles} evaluated triangles")


objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]
check_supports(objects)
check_bindings(objects)
check_panel_contacts(objects)
check_fixture_contacts(objects)
check_headboards(objects)
check_landmarks(objects)
check_choir_stands(objects)
check_reading_room(objects)
check_hall_fittings(objects)
check_prop_budget(objects)
for j in "123":
    for letter in "ABCD":
        check_room(j + letter)
for tag, total in [
    ("Writing desk", 360),
    ("Bentwood chair", 360),
    ("Study table", 32),
    ("Reader’s chair", 192),
    ("Stacks   /   double bay", 111),
    ("Bindings   /   shelf pair", 666),
]:
    count(objects, tag, total)
    print(f"{tag}: {total}")
for tag in (
    "Exercise books",
    "Satchel",
    "Geometry notes",
    "Stationery",
    "Teacher desk",
    "Chalkboard and tray",
    "School circular",
    "tied curtain",
):
    print(f"{tag}: {len(group(objects, tag))}")
print("All twelve teaching rooms passed the furnishing checks.")
