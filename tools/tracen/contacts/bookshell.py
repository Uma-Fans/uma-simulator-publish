"""Retain the exposed faces of each book run as the pre-modifier collision mesh."""


def shell(mesh):
    """Select broad faces of the two courses before the decorative modifier.

    _spine builds two cloth boards and a narrower insert. Keep the outside
    of each board, including both leaning covers, and every horizontal
    contact of a stack. The 1.4 mm seam inside a run is narrower than the
    radius of either the camera or the walker. Preserve reveals >= 4 mm.
    """
    sides = []
    for p in mesh.polygons:
        if p.area < 0.04:
            continue
        if abs(p.normal.z) > 0.9:
            yield p
        elif mesh.materials[p.material_index].name.startswith("Bindings"):
            sides.append(p)
    outer = []
    groups = iter(sides)
    for a, b, c, d in zip(groups, groups, groups, groups, strict=True):
        assert [q.index - a.index for q in (b, c, d)] == [2, 6, 8]
        assert b.normal.x < -0.9 and c.normal.x > 0.9
        outer.extend((b, c))
    outer.sort(key=lambda f: (round(f.center.z / 0.354), f.center.x))
    for i, f in enumerate(outer):
        step = 1 if f.normal.x > 0 else -1
        if 0 <= i + step < len(outer):
            n = outer[i + step]
            if (
                abs(n.center.x - f.center.x - step * 0.0014) < 0.00001
                and abs(n.normal.z) + abs(f.normal.z) < 0.00001
                and abs(n.center.z - f.center.z) < 0.1
                and (f.center.z - n.center.z) * 2 < 0.004
                and (n.center.y - f.center.y) * 2 < 0.004
            ):
                continue
        yield f
