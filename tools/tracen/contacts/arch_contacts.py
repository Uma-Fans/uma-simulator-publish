"""Contact surfaces for closed teaching bays and the sports halls' arched windows."""

import bmesh


def school_bay(mesh):
    """Preserve the two reveals, the sill and all 24 outer arch chords.

    At the interface between the 360 mm brickwork and its lining neither
    backing plane faces a room. The pane can continue behind the spandrel
    all the way to its bounding rectangle, without changing either depth.
    """
    # A parapet above the last level has no plaster backing. Retain the
    # inner brick face there even though it lies in the interface plane.
    lining_top = max(
        mesh.vertices[i].co.z
        for f in mesh.polygons if f.normal.y > 0.99999 and abs(f.center.y - 0.388) < 0.001
        for i in f.vertices
    )
    for face in mesh.polygons:
        if face.area < 0.15:
            continue
        if (
            abs(face.normal.y) > 0.99999
            and abs(face.center.y - 0.36) < 0.001
            and max(mesh.vertices[i].co.z for i in face.vertices) <= lining_top + 0.001
        ):
            continue
        if len(face.vertices) != 25:
            yield face
            continue
        points = [mesh.vertices[i].co for i in face.vertices]
        a, b = points[0], points[-1]
        crown = points[12].z
        assert abs(a.z - b.z) < 0.001 and crown > a.z and abs(face.normal.y) > 0.99999
        yield [a[:], (a.x, a.y, crown), (b.x, b.y, crown), b[:]]


def sports_window(mesh):
    """Join flat strips, keeping every turn of the curved head and drapery."""
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        bm.normal_update()
        # Apply the exporter's light fitting threshold before merging, so
        # fine bars don't become new obstacles by joining their neighbours.
        small = [face for face in bm.faces if face.calc_area() < 0.04]
        bmesh.ops.delete(bm, geom=small, context="FACES")
        bmesh.ops.dissolve_limit(
            bm, angle_limit=0.0008, verts=list(bm.verts), edges=list(bm.edges),
            delimit={"MATERIAL"},
        )
        for face in bm.faces:
            points = []
            for loop in face.loops:
                a = loop.link_loop_prev.vert.co
                b = loop.vert.co
                c = loop.link_loop_next.vert.co
                if (b - a).cross(c - b).length > (c - a).length * 1e-6:
                    points.append(b[:])
            assert len(points) >= 3, mesh.name
            yield points
    finally:
        bm.free()
