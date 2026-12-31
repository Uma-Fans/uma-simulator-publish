"""Loop geometry, path edging and clearance reservations."""

from itertools import pairwise

from craft import Mesh
from garden_walks.site import (
    E,
    W,
    Y,
    edge,
    flowers,
    grout,
    paths,
    post,
    put,
    reserved,
    rng,
    routes,
    sand,
    verge,
    walks,
)
from mathutils import Vector


def walk(name, coords, width=3.1, cycle=False, z=0.05):
    pts = [Vector(p) for p in coords]
    nodes = []
    for i in range(len(pts) if cycle else len(pts) - 1):
        p, q = pts[i], pts[(i + 1) % len(pts)]
        a = pts[i - 1] if i or cycle else p
        b = pts[(i + 2) % len(pts)] if cycle or i + 2 < len(pts) else q
        n = max(6, round((q - p).length / 1.05))
        for k in range(n):
            t = k / n
            nodes.append(
                p
                + (q - p) * ((3 - 2 * t) * t * t)
                + (q - a) * (0.5 * t * (1 - t) ** 2)
                + (b - p) * (0.5 * t * t * (t - 1))
            )
    nodes.append(pts[0] if cycle else pts[-1])
    walks[name] = (nodes, width / 2, cycle, z)


def pave():
    for name, (nodes, hw, cycle, z) in walks.items():
        others = [(p, hw + w + 1.25) for n, (points, w, _, _) in walks.items() if n != name for p in points]
        junctions = [any((p - q).length_squared < r * r for q, r in others) for p in nodes]
        _pave(name, nodes, hw, cycle, z, junctions)


def _pave(name, nodes, hw, cycle, z, junctions):
    g = Mesh()
    normals = []
    for i, p in enumerate(nodes):
        diff = (nodes[i + 1] if i + 1 < len(nodes) else nodes[1] if cycle else p) - (
            nodes[i - 1] if i > 0 else nodes[-2] if cycle else p
        )
        normals.append(Vector((-diff.y, diff.x)).normalized())
    for j, (p, q) in enumerate(pairwise(nodes)):

        def strip(m, a, b, up, drop, join=0, p=p, q=q, j=j):
            v = [
                (*(v + normal * w), h)
                for h in (drop, up)
                for v, normal, w in [
                    (p.lerp(q, join), normals[j], a),
                    (q.lerp(p, join), normals[j + 1], a),
                    (q.lerp(p, join), normals[j + 1], b),
                    (p.lerp(q, join), normals[j], b),
                ]
            ]
            g.add(m, v, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])

        crossing = junctions[j] or junctions[j + 1]
        half = hw + 0.118 if crossing else hw - 0.118
        strip(sand, -half, half, z, -0.025)
        for s in (-1, 1):
            # Retain the colour draw at every station so the trees keep their seed sequence.
            stone = rng.choice(edge)
            if not crossing:
                strip(grout, s * hw - 0.118, s * hw + 0.118, z + 0.001, -0.018)
                strip(stone, s * hw - 0.119, s * hw + 0.119, z + 0.011, z - 0.019, 0.008)
            if j % 33 == (0 if s == 1 else 16) and 5 < j < len(nodes) - 6:
                x, y = p + normals[j] * s * (hw + 0.58)
                if not any(
                    (x - u) ** 2 + (y - v) ** 2 < r * r for u, v, r in [(W, Y, 20), (E, Y, 16), (183, Y, 11)]
                ):
                    put(paths, "light", "Louvred promenade lamp", (*verge(x, y, 0.24), 0), post)
            if cycle and j % 41 in (7, 8, 9, 10, 11, 12):
                x, y = p + normals[j] * s * (hw + 1.1)
                flowers(x, y, (j // 41) % 3, j, 1.13)
    g.finish(name, paths)
    routes[name] = [(*p, z) for p in nodes]
    reserved.extend((p.x, p.y, hw + 2.65) for p in nodes[::2])
