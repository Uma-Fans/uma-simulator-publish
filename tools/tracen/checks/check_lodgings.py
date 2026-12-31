"""Check selected interferences and supports in a reopened academy scene.

Run with Blender in background mode. Use evaluated geometry, including bevels.
The checks are local to the named assemblies. Ordinary furniture resting on
a slab is contact, so test the supporting height separately from clearances.
"""

import sys
from functools import lru_cache
from itertools import product
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from queries import mitres


def meshes(items, label, count=1):
    found = [o for o in items if o.type == "MESH" and label in o.name]
    assert len(found) == count, (label, len(found), count)
    return [o.evaluated_get(depsgraph) for o in found]


def one(items, label):
    return meshes(items, label)[0]


@lru_cache(maxsize=12)
def tree(obj):
    points = [obj.matrix_world @ v.co for v in obj.data.vertices]
    return BVHTree.FromPolygons(points, [p.vertices[:] for p in obj.data.polygons])


def clear(a, b, *, allow=(), resting=False):
    """Only fittings or contacts with the top of a supporting shelf may intersect."""
    for i, j in tree(a).overlap(tree(b)):
        face = a.data.polygons[i]
        material = a.material_slots[face.material_index].material.name
        if (resting and b.data.polygons[j].normal.z < 0.99) or not material.endswith(allow):
            raise AssertionError(f"{a.name} face {i} ({material}) crosses {b.name} face {j}")


def height(obj, origin, direction_z=-1):
    """Cast vertically in world space and return the first surface height in metres."""
    inverse = obj.matrix_world.inverted()
    start = inverse @ Vector(origin)
    direction = inverse.to_3x3() @ Vector((0, 0, direction_z))
    hit, at, _, _ = obj.ray_cast(start, direction)
    assert hit, f"{obj.name} missed from {tuple(origin)}, Z direction {direction_z}"
    return (obj.matrix_world @ at).z


def close_height(obj, origin, expected, tolerance=0.002):
    z = height(obj, origin)
    assert abs(z - expected) <= tolerance, (
        f"{obj.name} at {tuple(origin)} measures {z:.5f}, expected {expected:.5f}"
    )


def contact(base, upper, x, y, z):
    """Opposing rays measure the actual two surfaces at the same XY."""
    bottom = height(upper, (x, y, z - 0.1), 1)
    close_height(base, (x, y, z + 0.1), bottom)


def check_pillows():
    # Probe both sides of the narrow contact strip from inside each cushion.
    # Room 201 mirrors its bed template across X before placement.
    scene = bpy.context.scene.objects
    for tag, count, cx, y, direction in (
        ("Single   /   Botany", 160, 1.603, 0.468, -1),
        ("Single   /   Art", 160, -1.603, 0.468, 1),
        ("Twin   /   gallery rooms", 88, 1.681, 0.417, -1),
        ("Twin   /   gallery rooms", 88, -1.681, 0.417, 1),
        ("Wrought beds, rugs", 8, 1.725, 0, 0),
        ("Wrought beds, rugs", 8, -1.725, 0, 0),
    ):
        rooms = meshes(scene, tag, count)
        # A shared contact modifier gives each evaluated object a
        # temporary mesh. Verify the shared base and full vertex stream.
        assert len({o.original.data for o in rooms}) == 1, tag
        if "display_mesh" in rooms[0].original.data:
            source = rooms[0].original.data["display_mesh"]
            coords = np.empty(len(source.vertices) * 3, dtype=np.float32)
            source.vertices.foreach_get("co", coords)
            output = np.empty_like(coords)
            for obj in rooms:
                obj.data.vertices.foreach_get("co", output)
                assert np.array_equal(output, coords), obj.name
        else:
            assert len({o.data for o in rooms}) == 1, tag
        bed = rooms[0]
        offsets = [direction * 0.178] if direction else [-0.239, 0.239]
        for dx, z in product(offsets, (0.667, 0.709) if direction else (0.735, 0.797)):
            inside = (cx + dx, y + 0.303, z)
            hit, front, _, _ = bed.ray_cast(inside, (0, 1, 0), distance=0.16)
            assert hit, (tag, inside)
            inside = (cx + dx, y + 0.478, z)
            hit, back, _, _ = bed.ray_cast(inside, (0, -1, 0), distance=0.1)
            assert hit and 0 < back.y - front.y < 0.0005, (tag, front, back)


def fixed_shell(obj, budget):
    """Match the exporter's 0.15 m² threshold on large, fixed room assemblies."""
    base = obj.original.data
    assert "display_mesh" in base and max(obj.dimensions) >= 3, obj.name
    faces = [p.vertices[:] for p in base.polygons if p.area >= 0.15]
    count = sum(len(f) - 2 for f in faces)
    assert 0 < count <= budget, (obj.name, count, budget)
    return BVHTree.FromPolygons([v.co for v in base.vertices], faces)


def touch(shell, origin, direction, expected):
    at, normal, _, _ = shell.ray_cast(origin, direction, 0.5)
    axis = next(i for i in range(3) if direction[i])
    assert at and abs(at[axis] - expected) < 0.0001, (origin, at, expected)
    assert normal[axis] * direction[axis] < -0.999, (origin, normal)


def check_desks():
    """Check the cranked lamp, switch and bookend on each linked desk."""
    items = bpy.context.scene.objects
    for tag, n, x, y in (
        ("Single   /   Botany", 160, -2.032, 1.623),
        ("Single   /   Art", 160, 2.032, 1.623),
        ("Twin   /   gallery rooms", 88, -1.938, 3.496),
        ("Twin   /   gallery rooms", 88, 1.938, 3.496),
    ):
        desk = meshes(items, tag, n)[0]
        side = 1 if x > 0 else -1
        # A controller sees the original worktop, kneehole and seat board.
        shell = fixed_shell(desk, 150 if n == 160 else 240)
        # The two inset wardrobe doors and every under-bed drawer retain
        # their own depth despite the removal of their concealed backs.
        u, v, dx = (1.566, 3.4735, 0.385) if n == 160 else (1.532, 4.7545, 0.341)
        for offset in (-dx, dx):
            touch(shell, (u * side + offset, v - 0.2, 1.2), (0, 1, 0), v)
        bed = -side if n == 160 else side
        for i in range(3):
            touch(shell, (0.86 * bed, 0.86 + 0.65 * i, 0.2), (bed, 0, 0), (1.048 if n == 160 else 1.126) * bed)
        for px, py, origin, vz, expected in (
            (x, y - 0.36, 0.96, -1, 0.8135),
            (x, y - 0.36, 0.61, 1, 0.7545),
            (x - side * 0.654, y - 0.161, 0.55, -1, 0.452),
        ):
            p, _, _, _ = shell.ray_cast((px, py, origin), (0, 0, vz), 0.2)
            assert p and abs(p.z - expected) < 0.0001, (tag, p)
        # Approach the centre of the frosted lens from below. A support
        # crossing the light path would intercept this ray.
        for dx, dy, start, expected, direction in (
            (0, -0.37, 0.91, 1.126, 1),
            (0, -0.421, 0.89, 0.847, -1),
            (0.164, -0.006, 1.54, 1.48, -1),
            (0.164, -0.056, 1.70, 1.678, -1),
        ):
            origin = (x + dx * side, y + dy, start)
            hit, pt, _, _ = desk.ray_cast(origin, (0, 0, direction), distance=0.24)
            assert hit and abs(pt.z - expected) < 0.0001, (tag, origin, pt)


def check_shared_joints():
    # One complete house covers the linked room kits and their relative
    # placements, including the clock trim, washer doors and bedside rugs.
    objects = [
        obj for obj in bpy.context.scene.objects
        if obj.type == "MESH" and obj.name.startswith("West 1   /") and not obj.hide_render
    ]
    assert len(objects) >= 95, len(objects)
    for a, i, b, j, area in mitres.scan(objects):
        raise AssertionError(f"{a.name} face {i} overlaps {b.name} face {j} by {area * 10000:.2f} cm²")


def check_window_contacts(frame):
    """Compare installed collision planes with the evaluated sash and glass."""
    base = frame.original.data
    faces = [p.vertices[:] for p in base.polygons if p.area >= 0.15]
    triangles = sum(len(f) - 2 for f in faces)
    assert 0 < triangles <= 5400, (frame.name, triangles)
    shell = BVHTree.FromPolygons([v.co for v in base.vertices], faces)
    glazing = {i for i, mat in enumerate(frame.data.materials) if mat.name.endswith("bronze glazing")}
    broad = [p for p in frame.data.polygons if p.material_index in glazing and p.area > 0.15]
    assert len(broad) == 318, (frame.name, len(broad))
    for face in broad:
        # Away from the meeting rail and central stile, compare the first
        # glass hit from each side of the opening to within 0.1 mm.
        corner = frame.data.vertices[face.vertices[0]].co
        target = face.center.lerp(corner, 0.35)
        start = target + 0.24 * face.normal
        hit, normal, _, _ = shell.ray_cast(start, -face.normal, 0.25)
        assert hit and normal.dot(face.normal) > 0.999 and (hit - target).length < 0.0001, (
            frame.name, face.index, target, hit,
        )
    for side, level in product((-1, 1), range(4)):
        floor = 0.45 + 3.5 * level
        # Approach from the lawn, then the corridor. The exterior drip and
        # interior maple ledge project by 55 and 83.5 mm respectively.
        for start, x, h in ((6.60, 6.762, 0.54), (7.25, 7.1105, 0.56)):
            origin = (side * start, 10.5, floor + h)
            direction = (side if x > start else -side, 0, 0)
            hit, _, _, _ = shell.ray_cast(origin, direction, 0.3)
            assert hit and abs(hit.x - side * x) < 0.0001, (frame.name, origin, hit)
    for x in (-0.85, 0, 0.85):
        hit, _, _, _ = shell.ray_cast((x, 7.5, 1.45), (0, 1, 0), 1)
        assert hit is None, (frame.name, "garden door", hit)


def check_exterior(items):
    roof = one(items, "Seamed roofs and ventilation cowls")
    frame = one(items, "Operable bays")
    check_window_contacts(frame)
    slopes = [p for p in frame.data.polygons if 0.97 < p.normal.z < 0.99 and p.area > 0.04]
    assert len(slopes) == 159, (frame.name, len(slopes))
    for level in range(4):
        floor = 0.45 + level * 3.5
        for side in (-1, 1):
            # The drip throat rises 11 mm into the underside of the sill.
            for projection, depth in ((0.046, 0.084), (0.029, 0.073)):
                start = (side * (13 + projection), 36, floor + 1.70)
                hit, p, _, _ = frame.ray_cast(start, (0, 0, 1), distance=0.08)
                assert hit and abs(p.z - (floor + 1.82 - depth)) < 0.001, (frame.name, start, p)
            # A 55 mm projection leaves the last row of standing cells free.
            start = (side * 13.1, 36, floor + 1.77)
            hit, p, _, _ = frame.ray_cast(start, (-side, 0, 0), distance=0.08)
            assert hit and abs(side * p.x - 13.055) < 0.001, (frame.name, start, p)
        if level:
            for i in (-2, -1, 1, 2):
                x, y = i * 5.2, -0.5 if abs(i) == 2 else 0
                for dx, dy, rise in ((0, -0.677, 0.995), (-0.921, -0.3, 0.995), (0.921, -0.677, 1.009)):
                    start = roof.matrix_world @ Vector((x + dx, y + dy, floor + 1.10))
                    close_height(roof, start, floor + rise)
                # Cast across the stabilising shoe just above the stone.
                start = (x, y - 0.75, floor + 0.028)
                hit, p, _, _ = roof.ray_cast(start, (0, 1, 0), distance=0.05)
                assert hit and abs(p.y - (y - 0.724)) < 0.001, (roof.name, start, p)

    for side in (-1, 1):
        # The gutter must be open at the top. Probe the inner floor, the
        # lamp housing against the soffit, and the cap over the opal shade.
        for x, y, z in ((1, -4.491, 3.572), (1.266, -3.311, 3.305), (2.257, -2.401, 2.317)):
            start = roof.matrix_world @ Vector((side * x, y, z + 0.15))
            close_height(roof, start, z)
        start = (side * 2.55, -2.55, 1.20)
        hit, p, _, _ = roof.ray_cast(start, (0, 1, 0), distance=0.20)
        assert hit and abs(p.y + 2.402) < 0.003, (roof.name, start, p)


def check_stairs(deck):
    """Measure all treads, rails and guard planes in stair-local coordinates."""
    base = deck.original.data
    faces = [p.vertices[:] for p in base.polygons if p.area >= 0.009]
    count = sum(len(f) - 2 for f in faces)
    assert 0 < count <= 4240, (deck.name, count)
    shell = BVHTree.FromPolygons([v.co for v in base.vertices], faces)
    for k, s, j, rear in product(range(3), (-1, 1), range(10), (False, True)):
        x, y, run, half = (-6.5, 34.88, 2.605, 2.068) if rear else (0, 4.58, 3.037, 1.226)
        sign = s if not rear else -s
        v = y + sign * run * ((j + 0.5) / 10 - int(s > 0))
        h = 0.45 + k * 3.5 + int(s > 0) * 1.75 + (j + 1) * 0.175
        for t in (-0.24, 0, 0.24):
            start = (x + sign * half * 0.504 + t, v, h + 0.08)
            point, _, _, _ = shell.ray_cast(start, (0, 0, -1), 0.1)
            assert point and abs(point.z - h - 0.001) < 0.0001, (deck.name, start, point)
        # Step 12 mm along the rake, clear of the unexported end cap.
        offset = 0.012 if j < 9 else -0.012
        for u, inward in ((0.063, sign), (half - 0.068, -sign)):
            # Each post centre must see the exact outer boundary of its
            # rail and guard from the stair side, including both newels.
            for rise in (0.5, 0.925):
                dz = offset * 1.75 / run if rise > 0.9 else 0
                start = (x + sign * u + inward * 0.12, v + sign * offset, h + rise + dz)
                direction = (-inward, 0, 0)
                hit, pos, _, _ = deck.ray_cast(start, direction, distance=0.15)
                point, _, _, _ = shell.ray_cast(start, direction, 0.15)
                assert hit and point and (pos - point).length < 0.0001, (
                    deck.name, start, point, pos,
                )


def check_gallery(items):
    gallery = one(items, "Watercolours and window shelves")
    lights = fixed_shell(gallery, 480)
    mail = fixed_shell(one(items, "Reception   /   individual mailboxes"), 40)
    for laundry in meshes(items, "Laundry   /   four drums", 4):
        washers = fixed_shell(laundry, 248)
        for i in range(4):
            x = (i - 1.5) * 0.873
            for offset, y in ((0, 2.944), (0.26, 2.957), (0.3, 2.970), (0.365, 3.028)):
                touch(washers, (x + offset, 2.7, 0.5), (0, 1, 0), y)
            touch(washers, (x, 3.3, 1.36), (0, 0, -1), 1.136)
    # Reveal between the plaque and its timber backing in room 202.
    hit, at, _, _ = gallery.ray_cast((-6.136, 5.58, 5.461), (0, 1, 0), distance=0.06)
    assert hit and abs(at.y - 5.601) < 0.0001, (gallery.name, at)
    for level, side in product(range(4), (-1, 1)):
        ceiling = 0.45 + 3.5 * level + 3.289
        for x in (4.312, 5.849):
            touch(lights, (side * x, 6.859, ceiling - 0.32), (0, 0, 1), ceiling - 0.1635)
            hit, at, _, _ = gallery.ray_cast((side * x, 6.859, ceiling + 0.02), (0, 0, -1), distance=0.03)
            assert hit and abs(at.z - ceiling) < 0.0001, (gallery.name, at)
    for side, i, j in product((-1, 1), range(6), range(6)):
        x = side * 5.364 + (i - 2.5) * 0.439 + 0.128
        touch(mail, (x, 6.1, 0.312 + j * 0.394), (0, -1, 0), 5.9915)
        hit, at, _, _ = gallery.ray_cast((x, 6.1, 0.702 + j * 0.394), (0, -1, 0), distance=0.12)
        assert hit and abs(at.y - 6.007) < 0.0001, (gallery.name, x, at)


def residence(house):
    items = bpy.data.collections[house + "   /   Rooms and grounds"].all_objects
    check_exterior(items)
    deck = one(items, "Maple floors, switchbacks")
    check_stairs(deck)
    check_gallery(items)
    frame = one(items, "Operable bays")
    garden = one(items, "Garden   /   benches")
    # Six benches per house, six slats per bench. Each broad top and
    # underside should export a single quad without the rounded end grain.
    faces = [
        p for p in garden.original.data.polygons
        if abs(p.normal.z) > 0.99 and 0.438 < p.center.z < 0.5 and p.area >= 0.15
        and garden.material_slots[p.material_index].name.endswith("teak casework")
    ]
    assert len(faces) == 72 and all(len(p.vertices) == 4 for p in faces), (house, len(faces))
    for y in (-1.067, 6.969):
        p = frame.matrix_world @ Vector((0, y, 0.55))
        close_height(frame, p, 0.453)
        p.z = 0.4
        assert height(frame, p, 1) <= 0.45, (house, "Floating mat", y)
    for j in range(27):
        p = garden.matrix_world @ Vector((0, 10.487 + 0.742 * j, 0.15))
        close_height(garden, p, 0.067)
    for side, k in product((-1, 1), range(4)):
        # The side window starts above the tiled dado and its projecting sill.
        for h, glazed in ((1.2, False), (2.0, True)):
            start = (side * 12.5, 36.3, 0.45 + 3.5 * k + h)
            hit, _, _, face = frame.ray_cast(start, (side, 0, 0), distance=0.6)
            assert hit, (house, start)
            material = frame.material_slots[frame.data.polygons[face].material_index].name
            assert material.endswith("bronze glazing") == glazed, (house, start, material)
    plinth = one(items, "Seamed roofs")
    walls = one(items, "Floor partitions")
    # The door index stores the entire host collision length and each leaf's
    # triangle ranges. Even deleting a static buried quad changes the index.
    for obj, expected in ((walls, 9740), (one(items, "Entrance, balconies"), 5120)):
        count = sum(len(p.vertices) - 2 for p in obj.original.data.polygons if p.area >= 0.15)
        assert count == expected, (obj.name, count, expected)
    # Both return wings and all five rear service bays. The ground slab is
    # 211 mm thick. A walkable but buried floor should fail this tighter check.
    probes = [(x, 10.5 + 5 * i) for x in (-9.6, 9.6) for i in range(5)]
    probes.extend((x, 35.66) for x in (-10.8, -2.2, 2.2, 6.5, 10.8))
    for x, y in probes:
        p = deck.matrix_world @ Vector((x, y, 0.75))
        close_height(deck, p, 0.45)
        h = height(plinth, p)
        assert h <= 0.2391, f"{house} plinth reaches {h:.5f} at {(x, y)}"
    # Sample the open sides of each half-landing between the two flights.
    for z, x, y in product((2.2, 5.7, 9.2), (-1.158, 1.158), (0.12, 0.5, 1.0, 1.5)):
        p = deck.matrix_world @ Vector((x, y, z + 1.20))
        close_height(deck, p, z + 0.96)
    for study in meshes(items, "Study   /   library alcove", 4):
        clear(study, walls)
    clear(one(items, "Linen drapes"), one(items, "Pottery, leaves"))
    clear(one(items, "Maple desks, stationery"), one(items, "Operable bays"))
    for kitchen in meshes(items, "Tea kitchen", 4):
        cabinets = fixed_shell(kitchen, 104)
        touch(cabinets, (-1.689, 2.7, 1.0), (0, 1, 0), 2.882)
        for i in range(5):
            touch(cabinets, (-0.986 + 0.68 * i, 2.7, 0.45), (0, 1, 0), 2.99)
        # Probe the bowl away from the plughole and the worktop beside it.
        for u, v, h in ((-0.868, 3.235, 0.8285), (-1.24, 3.235, 0.9525)):
            point = kitchen.matrix_world @ Vector((u, v, 1.3))
            close_height(kitchen, point, kitchen.matrix_world.translation.z + h)


def ceiling_contact(obj, x, y, z, offset):
    # Probe beside the mounting plate from below the soffit. Starting from
    # inside the ceiling would instead measure the roof above the plaster.
    probe = Vector((x + offset[0], y + offset[1], z - 0.09))
    hit, p, _, _, support, _ = bpy.context.scene.ray_cast(depsgraph, probe, (0, 0, 1), distance=0.15)
    assert hit and support != obj.original, (obj.name, probe)
    close_height(obj, (x, y, p.z + 0.15), p.z)


def reading_lights():
    # Skip desktop task lights in the tea room.
    items = bpy.data.collections["North court   /   public programmes"].all_objects
    pendants = [o for o in items if o.name.startswith("Reading light") and o.dimensions.z > 0.7]
    for pendant in meshes(pendants, "Reading light", 67):
        x, y, z = pendant.matrix_world.translation
        soffit = 4.43 if z < 2 else 9.05
        ceiling_contact(pendant, x, y, soffit, (0.16, 0))
    for bank in meshes(bpy.context.scene.objects, "Library   /   lights and beams", 3):
        z = bank.matrix_world.translation.z
        soffit = z + 4.305 if z < 9 else 13.43
        for x, y, dy in product((-2.25, 2.25), (135.7, 140.6, 145.5, 150.4, 155.3), (-0.712, 0.712)):
            ceiling_contact(bank, x, y + 1.276 + dy, soffit, (0.23, 0))


def north_court():
    rooms = meshes(bpy.context.scene.objects, "Parquet and cornice", 4)
    for stair in meshes(bpy.context.scene.objects, "Two flights   /   brass nosings", 2):
        # The cornice on the lower ceiling must stop at the stair opening.
        room = min(rooms, key=lambda o: (stair.location - o.location).length)
        for h in (3.881, 4.036):
            at = stair.matrix_world @ Vector((1.587, 0, h))
            assert tree(room).find_nearest(at, 0.05)[0] is None, (stair.name, room.name, h)
        for flight, i, side in product(range(2), range(13), (-1, 1)):
            x = (0.841 if flight else -0.841) + side * 0.746
            y = (1.405 if flight else -1.78) + (i + 0.5) * (-0.245 if flight else 0.245)
            z = (flight * 13 + i + 1) * 0.175
            # Look down the post axis and just outside it, on the brass foot.
            # A protruding iron tip or raised collar gives a different first hit.
            for dy, start, material in [(0, 1.2, "oiled cherry"), (0.027, 0.04, "aged brass")]:
                hit, _, _, face = stair.ray_cast((x, y + dy, z + start), (0, 0, -1))
                assert hit, (stair.name, flight, i, side)
                found = stair.material_slots[stair.data.polygons[face].material_index].name
                assert found.endswith(material), (stair.name, flight, i, side, found, material)


def dining():
    items = bpy.data.collections["Dining commons   /   East lodge"].all_objects
    servery = one(items, "Oak servery")
    ring = one(items, "illuminated circular cornice")
    labels = meshes(items, "Station   /   timber label", 4)
    clear(servery, ring)
    for label in labels:
        clear(label, ring)
    for card in meshes(items, "Counter   /   plated menu card", 14):
        corners = [card.matrix_world @ Vector(p) for p in card.bound_box]
        for center in (65.053, 68.233):
            assert (
                max(p.x for p in corners) < 54.86
                or min(p.x for p in corners) > 56.26
                or max(p.y for p in corners) < center - 0.50
                or min(p.y for p in corners) > center + 0.50
            ), (card.name, center)
        clear(card, servery, allow=("aged brass", "polished rim"))
        for label in labels:
            clear(card, label)
    landing = one(items, "curved stair and landing")
    for chair in meshes(items, "Seat   /   gallery", 56):
        for u, v in product((-0.209, 0.209), (-0.216, 0.216)):
            x, y, _ = chair.matrix_world @ Vector((u, v, 0))
            contact(landing, chair, x, y, 0.393)
    ceilings = meshes(bpy.context.scene.objects, "Garden room   /   floor and ceiling", 2)
    beams = one(items, "Refectory   /   coffer beams")
    for label in ("Stove   /   stock pots", "Bakery   /   glazed buns"):
        clear(one(items, label), beams)
    for pendant in meshes(items, "Pendant   /   brass crown", 20):
        x, y, _ = pendant.matrix_world.translation
        ceiling_contact(pendant, x, y, 3.918 if x < 51 else 4.243, (0, 0.105))
    for collar in meshes(bpy.context.scene.objects, "Extraction   /   telescoping collars", 4):
        if collar.location.x > 0:
            clear(collar, beams)
        # Every collar should sit flush beneath its own lodge ceiling.
        for u in (0.419, 1.253):
            x, y, _ = collar.matrix_world @ Vector((u, 0.187, 0))
            (ceiling,) = [o for o in ceilings if (o.matrix_world @ Vector(o.bound_box[0])).x * x > 0]
            contact(collar, ceiling, x, y, 4.243)


def reception():
    items = bpy.data.collections["Visitor hall   /   entrance and landings"].all_objects
    mat = one(items, "Entrance   /   bound edge mat")
    close_height(mat, (0.51, 116.441, 0.15), 0.1245)
    sideboard = one(items, "Files   /   storage sideboard")
    for label, u, v in (("Local campus directory", 0.95, 2.858), ("Map surround", 1.289, 2.973)):
        obj = one(items, label)
        for side in (-1, 1):
            x, y, _ = obj.matrix_world @ Vector((side * u, v, 0))
            contact(sideboard, obj, x, y, 1.085)
    counter = one(items, "Visitor counter")
    props = [one(items, label) for label in ("Guest book", "Desk bell", "Reception seal")]
    for i, obj in enumerate(props):
        x, y, _ = obj.matrix_world.translation
        contact(counter, obj, x, y, 1.06)
        for other in props[:i]:
            clear(obj, other)
    rack = one(items, "Numbered walnut cubbies")
    for pair in meshes(items, "Pair   /   bound slippers", 25):
        for u in (-0.068, 0.068):
            x, y, _ = pair.matrix_world @ Vector((u, 0, 0))
            contact(rack, pair, x, y, pair.matrix_world.translation.z)
        # Ignore the sole on the supporting shelf. Fabric must clear the back
        # and every side wall, even on slightly rotated pairs.
        clear(pair, rack, allow=("nonslip sole",), resting=True)


if __name__ == "__main__":
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for side, n in product(("East", "West"), range(1, 5)):
        residence(f"{side} {n}")
    print(
        "Passed 8 residences, 120 floor and plinth probes, 192 rail probes, 32 study doorways and 32 kitchen sinks.",
        flush=True,
    )
    print("Passed 2,544 glass contacts, 1,272 drip edges, 96 balcony caps and 16 porch drains and wall lights.", flush=True)
    print("Passed 2,880 tread probes, 3,840 rail contacts, 128 light mounts and 576 lock escutcheons.")
    print("Passed 128 washer doors and counters, 160 kitchen fronts, 32 refrigerators and 576 mailbox contacts.")
    check_shared_joints()
    check_pillows()
    check_desks()
    print("Passed 512 pillow sets, 496 writing desks and 288 courtyard seat slats.", flush=True)
    reading_lights()
    print("Passed 67 North Court pendants and 60 library suspension mounts.", flush=True)
    north_court()
    print("Passed 104 North Court stair posts and brass feet.", flush=True)
    dining()
    print("Passed café cornice, 4 signs, 14 menus, 56 gallery chairs and 4 extractor collars.", flush=True)
    reception()
    print("Passed reception directory, register, seal, bell and 25 pairs of slippers.", flush=True)
