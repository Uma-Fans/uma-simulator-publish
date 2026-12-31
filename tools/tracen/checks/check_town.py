"""Inspect the actual street meshes in a reopened Blender scene.

Use the cast plinth to locate each dwelling and large exterior panes to
check all four walls. Cast through each gateway towards the closed front
door. Inspect each shared definition once and test all neighbouring placements.
"""

import sys
from collections import Counter
from functools import cache
from itertools import product
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from queries import mitres


def values(faces, key, width=1, dtype=np.float32):
    data = np.empty(len(faces) * width, dtype)
    faces.foreach_get(key, data)
    return data.reshape(-1, width) if width > 1 else data


@cache
def inspect(mesh):
    faces = mesh.polygons
    pos = values(faces, "center", 3)
    normal = values(faces, "normal", 3)
    area = values(faces, "area")
    indices = values(faces, "material_index", dtype=np.int32)
    assert np.isfinite(pos).all() and (area > 1e-9).all(), mesh.name

    def material(*prefix):
        return np.asarray([m.name.startswith(prefix) for m in mesh.materials])[indices]

    if mesh.name.startswith(("Garden lane", "Residential block")):
        where = (
            material("Lanes • Cast stone")
            & (area > 40)
            & (normal[:, 2] > 0.999)
            & (abs(pos[:, 2] - 0.622) < 0.004)
        )
        plinths = pos[where]
        assert 1 <= len(plinths) <= 10, (mesh.name, len(plinths))
        panes = material("Lanes • Glazing ") & (area > 0.62)
        near = mesh.name.startswith("Garden lane")
        if near:
            # Each planted window box has a 38 mm foliage layer. Keep both
            # faces of its wind stream even where the trough hides the base.
            quads = values(faces, "loop_total", dtype=np.int32) == 4
            foliage = quads & material("Lanes • Garden leaf 0") & (abs(normal[:, 2]) > 0.99999)
            lids = pos[foliage & (normal[:, 2] > 0)]
            beds = pos[foliage & (normal[:, 2] < 0)]
            assert len(lids) == len(beds) > 0, mesh.name
            assert np.allclose(lids - beds, (0, 0, 0.038), atol=0.0001), mesh.name
        obj = next(o for o in bpy.context.scene.objects if o.data == mesh)
        base = pos[material("Horizon • Footpaths") & (area > 2000) & (normal[:, 2] > 0.99), 2]
        assert len(base) == 1
        undersides = material("Lanes • Terracotta walk") & (normal[:, 2] < -0.99)
        for x, y, _ in plinths:
            plot = (abs(pos[:, 0] - x) < 5) & (pos[:, 1] * y > 0)
            for axis, sign in product((0, 1), (-1, 1)):
                assert (plot & panes & (normal[:, axis] * sign > 0.99)).any(), (
                    mesh.name,
                    x,
                    y,
                    axis,
                    sign,
                )
            if near:
                assert (plot & material("Lanes • Plate glazing")).sum() >= 8
            side = 1 if y > 0 else -1
            door = pos[plot & panes & (abs(pos[:, 2] - 1.996) < 0.005) & (normal[:, 1] * side > 0.99)]
            assert len(door) == 1, (mesh.name, x, y, door)
            u, v, _ = door[0]
            path = pos[plot & undersides & (abs(pos[:, 0] - u) < 0.01) & (abs(pos[:, 1]) > 15.3)]
            assert len(path) == 1 and path[0, 2] <= base[0], (mesh.name, "path over pavement", path, base)
            for du, height in product((-0.34, 0, 0.34), (0.63, 1.29, 1.91)):
                # The glazing and ironwork are at slightly different depths.
                hit, pt, *_ = obj.ray_cast(Vector((u + du, side * 17.91, height)), Vector((0, -side, 0)))
                assert hit and abs(pt.y - v) < 0.143, (mesh.name, u, v, du, height, pt)
        return ("Perimeter houses" if near else "Outer houses", len(plinths))
    if mesh.name.startswith("Station quarter"):
        panes = material(
            "Horizon • Station • blue glazing",
            "Horizon • Living room windows",
            "Horizon • Reflective glazing",
        ) & (area > 0.6)
        for block, axis, sign in product((-1, 1), (0, 1), (-1, 1)):
            section = panes & (pos[:, 0] * block > 0) & (normal[:, axis] * sign > 0.99)
            assert section.sum() >= 4, (mesh.name, block, axis, sign)
        return ("Apartment buildings", 2)
    if mesh.name.startswith(("Town   /   Block Wall", "Town   /   Glass House")):
        panes = material("Town   /   Shopfront", "Town   /   Upper lights", "Town   /   Occupied rooms")
        for side in (-1, 1):
            assert (panes & (normal[:, 1] * side > 0.99) & (area > 0.34)).sum() >= 4, mesh.name
        return ("Shops" if "Block Wall" in mesh.name else "Station buildings", 1)
    return ("Gazebos", 1)


def check_conductors():
    """Match the two ends of each conductor to the actual porcelain crowns."""
    street = bpy.data.objects["Shopping lane   /   tiled arcade and services"]
    ends = [
        street.matrix_world @ f.center
        for f in street.data["display_mesh"].polygons
        if abs(f.normal.x) > 0.9 and f.center.z > 8
    ]
    posts = [o for o in bpy.context.scene.objects if o.name.startswith("Town   /   Cable Post")]
    assert len(posts) == 6 and len(ends) == 40, (len(posts), len(ends))
    for post in posts:
        crowns = [
            f.center
            for f in post.data.polygons
            if f.normal.z > 0.999 and 8.26 < f.center.z < 8.31
        ]
        assert len(crowns) == 5, (post.name, crowns)
        for crown in crowns:
            # Keep both the conductor and the widest shed clear of the shaft.
            assert abs(crown.y) > 0.19, (post.name, "shaft", crown)
            target = post.matrix_world @ crown
            matches = [p for p in ends if (p.xy - target.xy).length < 0.001 and abs(p.z - target.z) < 0.006]
            assert 1 <= len(matches) <= 2, (post.name, "wire", target, matches)
            for p in matches:
                ends.remove(p)
    assert not ends, ends


def check_street_joints():
    """Compare every street placement, including rotated copies of a shared mesh."""
    town = bpy.data.collections["Surroundings   /   City and distant hills"]
    objects = [
        o for o in town.all_objects
        if o.type == "MESH" and not o.hide_render and not o.name.startswith("Mountain silhouette")
    ]
    assert objects
    hits = list(mitres.cross_instances(objects))
    if hits:
        a, i, b, j, area = max(hits, key=lambda hit: hit[-1])
        raise AssertionError((len(hits), "street overlaps", a.name, i, b.name, j, area))

    # A strip could still run through a stall if either foot moved vertically.
    # Check horizontal clearance independently of coincident bottom faces.
    street = bpy.data.objects["Shopping lane   /   tiled arcade and services"]
    art = street.data["display_mesh"]
    paint = art.materials.find("Town   /   Awnings • cotton")
    assert paint >= 0
    # Retain every collision-bearing face except the two painted lines.
    def contacts(mesh):
        return [
            (p.material_index, tuple(mesh.vertices[i].co[:] for i in p.vertices))
            for p in mesh.polygons if p.area >= 0.15
        ]

    contacts_before = contacts(art)
    assert sum(slot == paint for slot, _ in contacts_before) == 8
    assert contacts(street.data) == [item for item in contacts_before if item[0] != paint]
    marks = []
    for face in art.polygons:
        finish = art.materials[face.material_index].name
        if face.normal.z > 0.99 and finish == "Town   /   Awnings • cotton":
            y = [(street.matrix_world @ art.vertices[v].co).y for v in face.vertices]
            marks.append((min(y), max(y)))
    assert len(marks) == 2
    (south, lower), (upper, north) = sorted(marks)
    assert upper - lower >= 4.6, marks
    rows = bpy.data.collections["Maple Street   /   Local shops"]
    fixtures = ("Cable Post", "Display Stall", "Sidewalk Sign", "Florist")
    trees = {}
    moved = []
    for obj in rows.all_objects:
        if obj == street or obj.type != "MESH":
            continue
        matrix = np.asarray(obj.matrix_world)
        xyz = values(obj.data.vertices, "co", 3) @ matrix[:3, :3].T + matrix[:3, 3]
        # At 20 m/s a step may land 2.80 m from the centre before braking.
        # Reserve both capsule radii and a further 15 mm on either side.
        low = xyz[xyz[:, 2] <= 2.3, 1]
        if len(low):
            assert low.max() <= 11.32 - 3.07 or low.min() >= 11.32 + 3.07, obj.name
        feet = xyz[xyz[:, 2] <= 0.151, 1]
        if len(feet):
            assert feet.max() <= south - 0.2 or feet.min() >= north + 0.2, (obj.name, marks)
        kind = obj.name.removeprefix("Town   /   ").split(".")[0]
        if kind in fixtures:
            assert abs(xyz[:, 2].min() - 0.147) < 0.0001, obj.name
            moved.append(obj)
        # Test the full envelope against neighbouring shopfronts and fittings,
        # including the angled display legs and the insulators above the awnings.
        trees[obj] = BVHTree.FromPolygons(xyz.tolist(), [p.vertices[:] for p in obj.data.polygons], epsilon=0.004)
    assert len(moved) == 21
    for obj in moved:
        for other, tree in trees.items():
            if obj != other:
                assert not trees[obj].overlap(tree), (obj.name, other.name)


def check_returns():
    """Check one placement per definition, including angled gate-wall junctions."""
    names = (
        "Residential block ", "Garden lane ", "Splayed return • ", "Wing wall • ", "Boundary wall • ",
        "Gatepost • ", "Return pier • ",
        "Town   /   Cable Post", "Town   /   Arc Lamp", "Roof stairwell   /   ladder feet",
        "Roof walk   /   capped vent", "Roof walks   /   weathered concrete paving",
        "West terrace   /   chestnut boards", "Avenue • limestone flags", "Gate • apron",
        "Forecourt • brick", "Side promenade", "Outer sidewalk", "Outer brick walk",
        "Side connection", "Garden connection", "Gate • inner throat",
    )
    definitions = {}
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and obj.name.startswith(names):
            definitions.setdefault(obj.data, obj)
    for prefix in names:
        assert any(o.name.startswith(prefix) for o in definitions.values()), prefix
    for a, i, b, j, area in mitres.scan(list(definitions.values())):
        raise AssertionError((a.name, i, b.name, j, area))


check_conductors()
check_returns()
check_street_joints()
counts = Counter()
for obj in bpy.context.scene.objects:
    if obj.type != "MESH" or not obj.name.startswith(
        (
            "Garden lane ",
            "Residential block ",
            "Station quarter ",
            "Town   /   Block Wall",
            "Town   /   Glass House",
            "Town   /   Gazebo",
        )
    ):
        continue
    assert not obj.hide_render and min(obj.scale) > 0, obj.name
    category, number = inspect(obj.data)
    counts[category] += number
assert counts["Shops"] == 16 and counts["Station buildings"] == 3 and counts["Gazebos"] == 1
assert counts["Perimeter houses"] and counts["Outer houses"] and counts["Apartment buildings"]
print(dict(counts))
print(
    "Verified", inspect.cache_info().currsize, "shared meshes and", sum(counts.values()), "town exteriors"
)
