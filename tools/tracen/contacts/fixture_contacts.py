"""Compact planar contacts. All dimensions and cutoffs are in local metres."""

from itertools import pairwise
from math import cos, pi, sin

from contacts import contact_mesh
from mathutils import Vector

# Only these assemblies have been surveyed for flat, rounded end faces.
# Match mesh names so linked placements with different object names stay linked.
FITTINGS = (
    "Ash chair   /   buttoned velvet", "Gallery bench", "Reader’s chair   /   bowed back",
    "Raked back   /   tip-up", "Concourse • bench", "Stop bench", "Settee   /   chenille",
    "Seat   /   curved ash", "Long settee", "Study table   /   pegged", "Workbench",
    "1C  /  Teacher desk", "1C  /  Chalkboard and tray", "1C  /  Classroom clock",
    "Wall master   /   Oak frame", "Wall master   /   Bucket", "Ward   /   schefflera",
    "Pendant   /   room", "Pendant   /   gallery", "Hexagonal garden light", "Study pendant",
    "Plant   /   ", "Coach   /   contoured moquette seat", "Coach   /   steel wheel",
    "Mirrors and four washbasins", "Strength • dual pulley trainer", "Strength • plate-loaded",
    "Strength • collar", "Cloth by colour", "Library   /   annual records", "Table   /   round maple",
)


def _shorten(points, error):
    """Replace a chain only when all its vertices lie within error of the chord."""
    n = len(points)

    def split(a, b):
        start = points[a % n]
        delta = points[b % n] - start
        limit = delta.length_squared
        worst, index = error, None
        for i in range(a + 1, b):
            p = points[i % n] - start
            distance = (p - delta * min(1, max(0, p.dot(delta) / limit))).length
            if distance > worst:
                worst, index = distance, i
        if index is None:
            return [start]
        return split(a, index) + split(index, b)

    far = max(range(n), key=lambda i: (points[i] - points[0]).length_squared)
    return split(0, far) + split(far, n)


def _outline(points, normal):
    """Keep the principal tangents of a round or filleted planar cap."""
    n = len(points)
    if n % 4:
        return points
    center = sum(points, Vector()) / n
    radius = (points[0] - center).length
    if all(abs((v - center).length - radius) < 1e-5 for v in points):
        # Match the original circumradius along the four principal axes.
        # Bound the sagitta for both the old and the new regular polygon.
        u = points[0] - center
        v = normal.cross(u)
        for count in range(12, n, 4):
            if radius * (1 - cos(pi / count)) < 0.003:
                return [center + u * cos(i * 2 * pi / count) + v * sin(i * 2 * pi / count)
                        for i in range(count)]
        return points

    # Four identical quarter rounds separated by straight runs.
    q = n // 4
    if q < 3:
        return points
    result = []
    for i in range(0, n, q):
        a, b = points[i], points[i + q - 1]
        u = (a - points[i - 1]).normalized()
        v = (b - points[(i + q) % n]).normalized()
        r = (b - a).length / 2**0.5
        if abs(u.dot(v)) > 0.0001 or (a + u * r - b - v * r).length > 1e-5:
            return points
        origin = a - v * r
        if any(abs((p - origin).length - r) > 1e-5 for p in points[i:i + q]):
            return points
        # Split large rounds at 45 degrees. The straight runs remain on
        # their original lines. Maximum normal displacement is under 3 mm.
        if r <= 0.023:
            result.extend((a + u * (r / 3), b + v * (r / 3)))
        elif r <= 0.06 and q > 3:
            result.extend((a + u * (r * 0.17), origin + (u + v) * (r * 0.725), b + v * (r * 0.17)))
        else:
            return points
    return result


def _contact(face, outline):
    # Keep the original polygon if the new chord would change the result
    # of either area test in export_campus.collision_faces. A tyre hub
    # clearing 0.04 m² by just 3.6 cm² would otherwise lose its end face.
    a = outline[0]
    area = sum((b - a).cross(c - a).dot(face.normal) for b, c in pairwise(outline[1:])) / 2
    if any((face.area >= limit) != (area >= limit) for limit in (0.04, 0.15)):
        return face
    return [v[:] for v in outline]


def fittings(mesh):
    for face in mesh.polygons:
        if face.area < 0.04:
            continue
        if len(face.vertices) < 12:
            yield face
            continue
        points = [mesh.vertices[i].co for i in face.vertices]
        outline = _outline(points, face.normal)
        if outline is points:
            yield face
        else:
            yield _contact(face, outline)


def exercises(mesh):
    """Only the outside of each cover is exposed to the desk's book well."""
    covers = [p for p in mesh.polygons if p.area >= 0.04 and len(p.vertices) == 12]
    assert len(covers) in (4, 8, 12), mesh.name
    for i in range(0, len(covers), 4):
        for face in (covers[i], covers[i + 3]):
            points = [mesh.vertices[j].co for j in face.vertices]
            yield _contact(face, _outline(points, face.normal))


def pictures(mesh):
    """Preserve the backing box, frame and each outward layer of the relief."""
    for face in mesh.polygons:
        if face.area < 0.04:
            continue
        if face.center.y < 0 and face.normal.y > 0.99:
            continue
        if len(face.vertices) <= 6:
            yield face
        else:
            assert face.normal.y < -0.99
            points = [mesh.vertices[j].co for j in face.vertices]
            yield _contact(face, _shorten(points, 0.002))


def asphalt(mesh):
    """Lane paint is a finish on a 78 mm slab, never a separate curb."""
    road = mesh.materials.find("Town   /   Asphalt")
    assert road >= 0
    for p in mesh.polygons:
        if p.material_index == road:
            yield p


def install(scene):
    meshes = [o for o in scene.objects if o.type == "MESH"]
    for prefix, profile in (
        ("Asphalt and lane markings", asphalt),
        (("Exhibition   /   landscape", "Studio   /   framed print"), pictures),
        (FITTINGS, fittings),
    ):
        contact_mesh.install([o for o in meshes if o.data.name.startswith(prefix)], profile, profile.__name__)
    contact_mesh.install([o for o in meshes if o.name.endswith("  /  Exercise books")], exercises, "Covers")
