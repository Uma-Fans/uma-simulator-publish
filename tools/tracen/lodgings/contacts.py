"""Contact geometry for the residence envelopes, furniture and stairs."""

from collections import defaultdict
from itertools import pairwise


def window_shell(mesh):
    """Keep both sides of each glazed reveal and the projections around it.

    The first 24 vertices of each bay are the masonry outline in window_wall.
    Project onto the horizontal run of that wall. Join the piers across slabs
    and continue the cornice mouldings across the narrow mortar joints only.
    """
    plaster = next(i for i, mat in enumerate(mesh.materials) if mat.name.endswith("almond roughcast"))
    walls = defaultdict(list)
    start = True
    for face in mesh.polygons:
        if face.material_index == plaster and start:
            first = face.vertices[0]
            v = [mesh.vertices[first + i].co for i in range(24)]
            # Local horizontal axes along the wall and into the room.
            axis = int(abs(face.normal.x) > 0.99)
            sign = 1 if v[3][axis] > v[0][axis] else -1
            depth = v[0][1 - axis]
            assert abs(abs(v[12][1 - axis] - depth) - 0.21) < 0.00001
            walls[axis, sign, depth].append((
                *(sign * v[i][axis] for i in range(4)),
                v[0].z, v[8].z, v[9].z,
            ))
        start = face.material_index != plaster
    assert sum(map(len, walls.values())) == 159
    result = []
    for key, bays in walls.items():
        result.extend(_wall(*key, bays))
    # Keep the full original slabs, downpipes, doormats and garden treads
    # following the final bay's teak skirting.
    last = max(p.index for p in mesh.polygons if mesh.materials[p.material_index].name.endswith("teak casework"))
    for p in mesh.polygons:
        if p.area >= 0.15 and (p.index > last or 0.97 < p.normal.z < 0.99):
            result.append([mesh.vertices[i].co[:] for i in p.vertices])
    return result


def _wall(axis, sign, depth, bays):
    faces = []
    strips = defaultdict(list)
    courses = defaultdict(list)

    def point(x, y, z):
        return (depth - sign * y, sign * x, z) if axis else (sign * x, depth + sign * y, z)

    def panel(x1, x2, y, bottom, top, inside=False):
        if (x2 - x1) * (top - bottom) >= 0.15:
            quad = [point(x, y, z) for x, z in ((x1, bottom), (x2, bottom), (x2, top), (x1, top))]
            faces.append(quad[::-1] if inside else quad)

    def ledge(x1, x2, y1, y2, z, underside=False):
        if (x2 - x1) * (y2 - y1) >= 0.15:
            quad = [point(x, y, z) for x, y in ((x1, y1), (x2, y1), (x2, y2), (x1, y2))]
            faces.append(quad[::-1] if underside else quad)

    for left, a, b, right, floor, low, high in bays:
        courses[round(a, 5), round(b, 5)].append((floor, low, high))
        strips[floor].append((left, right))
        # Keep both faces of the 28 mm glass, closing the edge inside
        # the sash. The uprights protect the reveal on either side.
        panel(a, b, 0.073, low, high)
        panel(a, b, 0.101, low, high, True)
        for x in (a, b):
            quad = [point(x, y, z) for y, z in ((0, low), (0.21, low), (0.21, high), (0, high))]
            if (high - low) * 0.21 >= 0.15:
                faces.append(quad if x == a else quad[::-1])
        # Retain the 55 mm nose and the bearing flats either side
        # of the throat. Broad sloping faces come from the source.
        x1, x2 = a - 0.103, b + 0.103
        ledge(x1, x2, -0.020, 0.179, low - 0.084, True)
        ledge(x1, x2, -0.004, 0.179, low - 0.020)
        panel(x1, x2, -0.055, low - 0.084, low - 0.031)
        # Indoor maple ledge and cast stone head.
        for projection, y1, y2, bottom, top in (
            (0.0805, 0.0945, 0.2935, low - 0.0665, low + 0.0025),
            (0.1025, -0.126, 0.054, high + 0.0055, high + 0.0925),
        ):
            x1, x2 = a - projection, b + projection
            ledge(x1, x2, y1, y2, bottom, True)
            ledge(x1, x2, y1, y2, top)
            panel(x1, x2, y2 if y1 > 0 else y1, bottom, top, y1 > 0)

    def wall(x1, x2, z1, z2):
        panel(x1, x2, 0, z1, z2)
        panel(x1, x2, 0.21, z1, z2, True)

    # Keep the two ground-floor returns beside the courtyard door separate
    # from the continuous piers above. Join all other bays through the slab.
    piers = defaultdict(list)
    for floor in strips:
        spans = sorted((u, a, b, v) for u, a, b, v, z, _, _ in bays if z == floor)
        for x, y in _runs([(left, right) for left, a, b, right in spans]):
            prev = x
            for _, a, b, _ in spans:
                if x < a < y:
                    piers[prev, a].append(floor)
                    prev = b
            piers[prev, y].append(floor)
    for (a, b), levels in piers.items():
        wall(a, b, min(levels), max(levels) + 3.5)
    for (a, b), openings in courses.items():
        z = min(openings)[0]
        for _, low, high in sorted(openings):
            wall(a, b, z, low)
            z = high
        wall(a, b, z, max(strips) + 3.5)
    for floor, spans in strips.items():
        for left, right in _runs(spans):
            panel(left, right, 0.2315, floor + 0.004, floor + 0.122, True)
            panel(left, right, -0.154, floor + 3.2475, floor + 3.4445)
            panel(left, right, 0.226, floor + 3.2475, floor + 3.4935, True)
            ledge(left, right, -0.154, 0.226, floor + 3.2475, True)
            ledge(left, right, -0.154, 0.226, floor + 3.4445)
    return faces


def _runs(spans):
    """Stop the lower courtyard wall at both sides of its garden door."""
    (a, b), *rest = sorted(spans)
    for left, right in rest:
        if left > b + 0.00001:
            yield a, b
            a = left
        b = right
    yield a, b


def _bounds(mesh, face):
    coords = [mesh.vertices[i].co for i in face.vertices]
    return tuple((min(axis), max(axis)) for axis in zip(*coords))


def _buried(face, twin):
    """Broad faces that meet another solid or face an inaccessible wall gap."""
    x, y, z = face.center
    n = face.normal
    if n.z < -0.99:
        # Bottoms of plinths, worktops, wardrobe lids and storage boxes.
        return z < 0.08 or round(z, 4) in (0.979, 2.115, 2.161, 2.4415)
    if n.z > 0.99:
        # Buried plinth caps, casework and upper faces of the ceiling light.
        return 0.04 < z < 0.08 or z > 3.1 or round(z, 4) == 2.1185
    if n.y > 0.99:
        if y > (5.3 if twin else 4.03):
            return True
        # Desk pedestal, dresser drawers and both layers of wardrobe doors.
        backs = (4.232, 4.7735, 4.8235) if twin else (2.359, 3.4925, 3.5325, 3.5425)
        return round(y, 4) in backs
    if n.y < -0.99:
        # Inside cheek of the pedestal at the end of the writing desk.
        return round(y, 4) == (4.2065 if twin else 2.3335)
    if n.x * x > 0.99 * abs(x):
        # Wall-facing backs of fitted furniture and inner drawer surfaces
        # embedded in each bed base. Keep both exposed ends of every bed.
        return abs(x) > (2.22 if twin else 2.29) or (abs(x) < 1.2 and round(z, 4) == 0.217)
    return False


def _mail_front(mesh, faces):
    """Bridge 27 × 23 mm reveals in one six-by-six bank of closed boxes."""
    points = [mesh.vertices[i].co for face in faces for i in face.vertices]
    x, y, z = zip(*points)
    assert len(faces) == 36 and max(y) - min(y) < 0.00001
    return [(a, y[0], b) for a, b in (
        (min(x), min(z)), (min(x), max(z)), (max(x), max(z)), (max(x), min(z))
    )]


def _utility(mesh, p, material):
    """Only omit surfaces enclosed by adjacent cabinets or flush with a wall."""
    x, y, z = p.center
    n = p.normal
    if (n.z > 0.99 and z > 3.1) or (n.z < -0.99 and z < 0.08):
        return False
    if "Laundry" in mesh.name:
        # Keep the complete 20-sided washer doors and all three front depths.
        if material.endswith("lacquer") or (n.y > 0.99 and y > 3.7):
            return False
        # Four cases fitted side by side under the folding counter.
        if y > 3 and (n.z < -0.99 or (n.z > 0.99 and z < 1.1)):
            return False
        return not (abs(n.x) > 0.99 and abs(x) < 1.70)
    assert "Tea kitchen" in mesh.name
    if n.y > 0.99 and (y > 3.7 or round(y, 4) in (3.044, 2.96)):
        return False
    if n.x * x > 2.03:
        return False
    # Five units between the refrigerator and the wall. Retain each
    # cabinet front, each drawer front and the exposed end cheek.
    if y > 3 and z < 0.91 and material.endswith("teak casework"):
        return n.y < -0.99 or (n.x < -0.99 and x < -1.3)
    return not (n.z > 0.99 and z < 0.1)


def cabinet_shell(mesh):
    """Fixed gallery fittings, washers and utility casework."""
    banks = defaultdict(list)
    for p in mesh.polygons:
        if p.area < 0.15:
            continue
        x, _, z = p.center
        n = p.normal
        mat = mesh.materials[p.material_index].name
        if "Watercolours" in mesh.name:
            # Keep shelves, frame fronts and undersides of trays and lenses.
            if n.x * x > 0 or (n.z > 0.99 and not mat.endswith("blond maple")) or mat.endswith("lacquer"):
                continue
        elif "mailboxes" in mesh.name:
            if mat.endswith("teak casework"):
                if n.y > 0:
                    banks[x > 0].append(p)
                continue
            if mat.endswith("lacquer") or (n.z < -0.99 and z < 0.1):
                continue
        elif not _utility(mesh, p, mat):
            continue
        yield p
    for bank in banks.values():
        yield _mail_front(mesh, bank)


def room_shell(mesh):
    """Drop the backs of fitted panels and joints inside the bedding.

    Only compare parallel broad faces. E.g. keep every outward-facing
    drawer front but remove its back if covered by the carcass behind it.
    """
    twin = "Twin" in mesh.name
    panels = defaultdict(list)
    for face in mesh.polygons:
        if face.area < 0.15 or _buried(face, twin):
            continue
        # The bottom of the mattress is inside the bed base, and
        # the broad cushion rests on top of that same mattress.
        if face.normal.z < -0.999 and len(face.vertices) in (12, 16):
            continue
        axis = max(range(3), key=lambda i: abs(face.normal[i]))
        if len(face.vertices) != 4 or abs(face.normal[axis]) < 0.99999:
            yield face
            continue
        extents = _bounds(mesh, face)
        u, v = (extents[i] for i in range(3) if i != axis)
        depth = face.center[axis] * face.normal[axis]
        panels[axis, face.normal[axis] > 0].append((face, depth, u, v))
    for group in panels.values():
        for face, d, u, v in group:
            if any(
                0.0001 < z - d < 0.1
                and a[0] <= u[0] + 0.0001 and a[1] >= u[1] - 0.0001
                and b[0] <= v[0] + 0.0001 and b[1] >= v[1] - 0.0001
                for _, z, a, b in group
            ):
                continue
            yield face


def stair_shell(mesh):
    """Keep both stair silhouettes and replace each picket row by its envelope.

    The sloping rails and wider newels keep every contact face. Only the
    narrow vertical pickets merge into straight runs between them. A guard
    follows the rake, with its ends at the first and last post edges.
    """
    rows = defaultdict(list)
    edges = defaultdict(list)
    skip = 0
    for face in mesh.polygons:
        if face.index < skip:
            continue
        if face.normal.z < -0.999 and face.area < 0.003:
            # Mesh.box emits the bottom and top before the four sides.
            cap = mesh.polygons[face.index + 1]
            h = round(cap.center.z - face.center.z, 4)
            if h in (0.919, 0.925, 0.929, 0.944, 0.965):
                assert cap.normal.z > 0.999
                x, y, _ = _bounds(mesh, face)
                z = face.center.z
                # Group landing posts along X, side returns along Y.
                along_x = h in (0.929, 0.965) or (h == 0.919 and (y[0] < 0.1 or y[1] > 38.69))
                # At the top floor the front and rear rails share a height.
                if along_x:
                    key = 0, h, round(z, 4), round(y[0], 4)
                else:
                    key = 1, h, int((z - 0.4) / 3.5), round(x[0], 4)
                rows[key].append((x, y, (z, cap.center.z)))
                skip = face.index + 6
                continue
        if face.area < 0.009:
            continue
        material = mesh.materials[face.material_index].name
        # The dark strips lie inside the maple treads, and the oak
        # blocks end inside the tread. Keep their exposed soffits.
        if material.endswith("lacquer") or (material.endswith("oiled oak") and face.normal.z > 0.99):
            continue
        if material.endswith(("maple plank floor", "porcelain floor")) and abs(face.normal.z) < 0.001:
            axis = int(abs(face.normal.y) > 0.99)
            extent = _bounds(mesh, face)
            key = axis, round(face.center[axis], 4), round(face.center.z, 4)
            edges[key].append((face, face.normal[axis], *extent[1 - axis]))
            continue
        yield face
    # Adjacent slab edges meet under the maple finish. Drop a face only
    # when an opposite edge covers the whole interval. Keep stairwell lips.
    for group in edges.values():
        for face, side, a, b in group:
            if not any(d * side < 0 and u <= a + 0.0001 and v >= b - 0.0001 for _, d, u, v in group):
                yield face
    for (axis, _, _, _), row in rows.items():
        assert len(row) in (8, 9, 15, 17, 29), row
        yield from _guard(row, axis)


def _guard(row, axis):
    ordered = sorted(row, key=lambda p: p[axis])
    first, last = ordered[0], ordered[-1]
    for a, b in pairwise(ordered):
        # Do not bridge a gap between separate rails.
        assert 0 < b[axis][0] - a[axis][1] < 0.275, (a, b)

    def point(i, j, k):
        x, y, z = (first, last)[(i, j)[axis]]
        return x[i], y[j], z[k]

    bottom = [point(i, j, 0) for i, j in ((0, 0), (1, 0), (1, 1), (0, 1))]
    top = [point(i, j, 1) for i, j in ((0, 0), (1, 0), (1, 1), (0, 1))]
    for i in range(4):
        yield bottom[i - 1], bottom[i], top[i], top[i - 1]
