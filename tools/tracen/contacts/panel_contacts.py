"""Local collision outlines for the pressed desks and ash bookcase caps."""


def _mitre(points):
    # Each circular quadrant starts and ends on a straight edge. Shorten
    # each setback to 2/3 of the fillet radius. The chord then straddles
    # the original arc, retaining all four extrema, winding and elevation.
    n = len(points) // 4
    for i in range(0, len(points), n):
        a, b = points[i], points[i + n - 1]
        for p, q in ((a, points[i - 1]), (b, points[(i + n) % len(points)])):
            along = (p - q).normalized()
            yield (p + along * (b - a).length / (3 * 2**0.5))[:]


def desk(mesh):
    """Keep both faces of each cheek and the open space under the book well."""
    for p in mesh.polygons:
        if p.area < 0.04:
            continue
        points = [mesh.vertices[i].co for i in p.vertices]
        if abs(p.normal.y) > 0.99:
            # Keep all 16 chords on the inside, including the knee bow.
            # On the outside simplify only the shallow tails of the bow.
            assert len(points) == 21
            if p.center.y * p.normal.y < 0:
                yield p
                continue
            flip = p.normal.y > 0
            ordered = points[::-1] if flip else points
            curve = [v[:] for i, v in enumerate(ordered) if i not in (5, 7, 17, 19)]
            yield curve[::-1] if flip else curve
        else:
            assert len(points) in (20, 24)
            yield list(_mitre(points))


def case(mesh):
    """Protect the original 28 shelf faces. Skip the buried coping joint."""
    for p in mesh.polygons:
        if p.area < 0.04:
            continue
        if len(p.vertices) == 4:
            # Ends buried in the backboard, applied walnut fronts and
            # ash stiles respectively. Keep the four outer beading planes.
            if abs(p.normal.y) > 0.999 and round(p.center.y, 4) in (0.125, -0.285, -0.2815):
                continue
            if abs(p.normal.x) > 0.999 and round(abs(p.center.x), 4) == 1.132:
                continue
            yield p
        else:
            assert len(p.vertices) == 16 and abs(p.normal.z) > 0.999
            if round(p.center.z, 4) not in (0.088, 2.315):
                yield list(_mitre([mesh.vertices[i].co for i in p.vertices]))


def pavement(mesh):
    """A continuous stone bed supports the walker under both painted lines."""
    paint = mesh.materials.find("Town   /   Awnings • cotton")
    assert paint >= 0
    for p in mesh.polygons:
        if p.area >= 0.15 and p.material_index != paint:
            yield p


def parquet(mesh):
    """One uninterrupted bearing surface over the trainer room subfloor."""
    xs, ys, zs = zip(*(v.co for v in mesh.vertices))
    z = max(zs)
    assert z - min(zs) < 0.00001
    yield [(min(xs), min(ys), z), (max(xs), min(ys), z),
           (max(xs), max(ys), z), (min(xs), max(ys), z)]
