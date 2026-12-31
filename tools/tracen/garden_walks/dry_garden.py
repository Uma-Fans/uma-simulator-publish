"""Boulders, lanterns, bamboo and planting for the dry garden."""

from itertools import pairwise
from math import cos, pi, sin, sqrt, tau

from craft import Mesh, bulb, iron, teak
from garden_walks.site import (
    W,
    Y,
    bamboo,
    basalt,
    blade,
    cypress,
    flowers,
    gravel,
    green,
    leaf,
    moss,
    put,
    radial,
    reeds,
    rng,
    rocks,
    stone,
)
from mathutils import Vector


def boulder(g, k):
    n = 11
    phase = rng.random()
    radii = [rng.uniform(0.81, 1.2) for i in range(n)]
    vertices = []
    for j, (size, z) in enumerate([(1, -0.12), (1.04, 0.19), (0.827, 0.69), (0.49, 0.95), (0.18, 1.014)]):
        for i in range(n):
            a = i * tau / n + phase + sin(j * 0.73 + i) * 0.134
            r = size * radii[i] * rng.uniform(0.8, 1.18)
            vertices.append(
                (r * cos(a) + 0.2 * z, r * sin(a), z + rng.uniform(-0.11, 0.09) * size + 0.103 * r * sin(a))
            )
    faces = [tuple(reversed(range(n))), tuple(range(4 * n, 5 * n))]
    for j in range(4):
        for i in range(n):
            l = j * n + i
            r = j * n + (i + 1) % n
            faces.extend([(l, r, r + n), (l, r + n, l + n)])
    g.add(rocks[k % 3], vertices, faces, True)


def lantern(g):
    g.turn(
        basalt,
        0,
        0,
        [(0, 0.391), (0.085, 0.406), (0.15, 0.389), (0.2, 0.279), (0.238, 0.318), (0.257, 0.316)],
        8,
        smooth=False,
    )
    g.turn(
        basalt,
        0,
        0,
        [(0.256, 0.214), (0.301, 0.222), (0.362, 0.162), (0.707, 0.127), (0.742, 0.164), (0.796, 0.142)],
        12,
    )
    g.turn(
        basalt,
        0,
        0,
        [(0.781, 0.213), (0.84, 0.284), (0.881, 0.328), (0.935, 0.328), (0.971, 0.252)],
        6,
        smooth=False,
    )
    g.turn(bulb, 0, 0, [(0.97, 0.224), (1.342, 0.224)], 6, smooth=False)
    for i in range(6):
        a = tau * i / 6
        g.box(basalt, 0.236 * cos(a), 0.236 * sin(a), 1.157, 0.068, 0.085, 0.392, a)
        for k in (-1, 1):
            g.box(
                teak,
                0.198 * cos(a + pi / 6) + k * 0.039 * sin(a + pi / 6),
                0.198 * sin(a + pi / 6) - k * 0.039 * cos(a + pi / 6),
                1.157,
                0.014,
                0.011,
                0.366,
                a + pi / 6,
            )
    g.turn(
        basalt,
        0,
        0,
        [
            (1.339, 0.292),
            (1.38, 0.323),
            (1.403, 0.535),
            (1.478, 0.542),
            (1.461, 0.437),
            (1.52, 0.26),
            (1.626, 0.132),
        ],
        6,
        smooth=False,
    )
    g.turn(
        basalt,
        0,
        0,
        [(1.612, 0.117), (1.656, 0.138), (1.698, 0.082), (1.76, 0.105), (1.804, 0.073), (1.885, 0.018)],
        10,
    )


def cane(g):
    for k in range(8):
        p = radial(k * 2.4, rng.uniform(0.06, 1.37))
        head = radial(rng.random() * tau, rng.uniform(0.08, 1.16), rng.uniform(4.4, 8.8))
        radius = rng.uniform(0.033, 0.064)
        g.rod(bamboo, p, p + head, radius, 8, radius * 0.56)
        for j in range(1, 17):
            t = j / 17
            pt = p + head * t
            g.rod(reeds, pt, pt + head * 0.003, radius * (1.076 - 0.41 * t), 7)
            if j < 7:
                continue
            a = k * 2.4 + j * 2.4 + rng.uniform(-0.45, 0.45)
            b = radial(a, rng.uniform(0.48, 1.13), rng.uniform(0.15, 0.74))
            g.rod(leaf[1], pt, pt + b, 0.017, 5, 0.003)
            for m in range(12):
                tip = pt + b * (0.15 + 0.077 * m)
                blade(
                    g,
                    rng.choice(leaf),
                    tip,
                    a + (-1) ** m * rng.uniform(0.15, 1.17),
                    rng.uniform(0.22, 0.39),
                    0.034,
                    rng.uniform(-0.29, 0.045),
                )


def cloud_pine(g):
    trunk = [
        (0, 0, 0),
        (-0.13, -0.12, 0.73),
        (0.24, -0.05, 1.18),
        (0.43, 0.12, 1.43),
        (0.31, 0.32, 2.14),
        (0.01, 0.35, 2.43),
        (0.28, 0.16, 2.96),
    ]
    for j, (a, b) in enumerate(pairwise(trunk)):
        g.rod(teak, a, b, 0.175 - 0.02 * j, 10, 0.164 - 0.02 * j)
        g.ell(teak, *b, *([0.164 - 0.02 * j] * 3), 8)
    for i in range(12):
        origin = Vector(trunk[1 + i // 2])
        a = i * 2.4 + 0.69
        b = radial(a, rng.uniform(1.1, 1.71) * (1 - i / 15), 0.31)
        joint = origin + b * 0.57 + radial(a + 0.6, 0.21, 0.12)
        g.rod(teak, origin, joint, 0.094 - 0.004 * i, 8, 0.051)
        g.rod(teak, joint, origin + b, 0.067 - 0.003 * i, 8, 0.026)
        for j in range(6):
            end = origin + b + radial(j * 2.4, rng.uniform(0.03, 0.49), rng.uniform(0.05, 0.33))
            g.rod(teak, origin + b, end, 0.026, 5, 0.01)
            for tk in range(8):
                tuft = end + radial(tk * 2.4, rng.uniform(0.02, 0.41), rng.uniform(-0.085, 0.091))
                g.ell(
                    rng.choice([leaf[0], leaf[4], leaf[1]]),
                    *tuft,
                    rng.uniform(0.161, 0.29),
                    rng.uniform(0.159, 0.251),
                    0.153,
                    5,
                    # Stagger the facets of neighbouring needle clusters.
                    phase=a + 0.41 * j + 0.72 * tk,
                )
                for k in range(11):
                    p = tuft + radial(2.4 * k, rng.uniform(0.015, 0.166), 0.089)
                    blade(
                        g,
                        rng.choice([leaf[0], leaf[4], leaf[1], leaf[3]]),
                        p,
                        2.4 * k,
                        0.088,
                        0.031,
                        rng.uniform(0.067, 0.158),
                    )
            for k in range(21):
                d = k * 2.4
                p = end + radial(d, rng.uniform(0.12, 0.47), 0.08)
                blade(g, rng.choice(leaf[:4]), p, d, 0.16, 0.044, 0.16)


def stillness():
    # The rake lines are low ridges. Every ridge meets the nearest island's
    # outer ripple at the edge of the island, keeping the gravel readable at eye height.
    g = Mesh()
    g.box(gravel, 0, 0, 0.026, 22.2, 12.6, 0.09)
    islands = [(-6.3, 1.1, 3.29), (1.34, -1.41, 3.66), (7.05, 2.95, 2.12), (8.46, -3.94, 1.53)]
    for s in (-1, 1):
        for i in range(26):
            g.box(basalt, -11.05 + (i + 0.5) * 0.85, s * 6.38, 0.081, 0.841, 0.265, 0.16)
        for i in range(15):
            g.box(basalt, s * 11.18, -6.45 + (i + 0.5) * 0.86, 0.081, 0.261, 0.851, 0.16)
    for j in range(74):
        v = (j - 36.5) * 0.168
        cuts = sorted(
            (x - sqrt(r * r - (y - v) ** 2), x + sqrt(r * r - (y - v) ** 2))
            for x, y, r in islands
            if abs(y - v) < r
        )
        l = -11.044
        for lo, hi in cuts + [(11.044, 11.044)]:
            if lo > l:
                pts = [(u, v + a, z) for u in (l, lo) for a, z in [(-0.059, 0.07), (0, 0.089), (0.059, 0.07)]]
                g.add(gravel, pts, [(0, 3, 4, 1), (1, 4, 5, 2)], True)
            l = hi
    for j, (x, y, r) in enumerate(islands):
        for k in range(int(r * 0.59 / 0.155)):
            R = r - 0.032 - k * 0.155
            verts = [
                (x + (R + d) * cos(tau * i / 72), y + (R + d) * sin(tau * i / 72), z)
                for i in range(73)
                for d, z in [(-0.063, 0.069), (0, 0.093), (0.063, 0.069)]
            ]
            g.add(
                gravel,
                verts,
                [
                    (i * 3 + k, i * 3 + k + 1, i * 3 + k + 4, i * 3 + k + 3)
                    for i in range(72)
                    for k in range(2)
                ],
                True,
            )
        g.ell(moss, x, y, 0.06, r * 0.519, r * 0.49, 0.317, 18)
        for k in range(8):
            a = k * 2.4
            dist = 0 if k == 0 else 0.43 * r
            h = r * 0.59 if k == 0 else rng.uniform(0.251, 0.92)
            w = r * 0.288 if k == 0 else rng.uniform(0.19, 0.62)
            m = (k + j) % 5
            put(
                stone,
                ("rock", m),
                "Island   /   weathered granite",
                (W + x + dist * cos(a), Y + y + dist * sin(a), 0.081),
                lambda b, m=m: boulder(b, m),
                a,
                (w, 0.86 * w, h),
            )
        if j in (0, 2):
            put(
                stone,
                "pine",
                "Trained black pine",
                (W + x + 0.29 * r, Y + y + 0.24 * r, 0.167),
                cloud_pine,
                0.79 * j,
            )
    g.finish("Dry stream   /   four islands, gravel and rake marks", stone, (W, Y, 0))
    for x, y in [
        (-10.21, -7.46),
        (9.89, 6.968),
        (7.958, -7.42),
        (-7.7, 6.976),
        (-12.19, 2.39),
        (12.29, -1.88),
    ]:
        put(stone, "lantern", "Six-sided stone lantern", (W + x, Y + y, 0), lantern, pi / 6)
        for k in range(3):
            flowers(W + x - 1.2 + k * 0.71, Y + y + 0.55, 1, k, 0.78)
    for s in (-1, 1):
        for i in range(14):
            x = W + s * rng.uniform(17.2, 19.5)
            y = Y + (i - 6.5) * 2.69
            if abs(y - Y) < 4.3:
                continue
            put(green, ("cane", i % 2), "Grove   /   green bamboo", (x, y, 0), cane, i * 2.4)
        for i in range(14):
            x = W + (i - 6.5) * 2.44
            y = Y + s * rng.uniform(13.98, 16.48)
            if s == 1 and abs(x - W) < 7:
                y += 3.45
            put(green, ("cane", i % 2), "Grove   /   green bamboo", (x, y, 0), cane, i * 2.4)

    # Tied screen panels have irregular joints and binding at each rail.
    def screen(g):
        for j in range(20):
            x = (j - 9.5) * 0.092
            g.rod(reeds, (x, 0, 0.079), (x, 0, rng.uniform(1.171, 1.215)), 0.047, 7)
        for k in (0, 1):
            g.rod(teak, (-0.93, -0.062, 0.332 + 0.572 * k), (0.93, -0.062, 0.332 + 0.572 * k), 0.044, 8)
            for j in (-0.747, -0.283, 0.283, 0.747):
                for s in (-1, 1):
                    g.rod(
                        iron,
                        (j + 0.04 * s, -0.11, 0.275 + 0.572 * k),
                        (j - 0.04 * s, -0.11, 0.385 + 0.572 * k),
                        0.009,
                        5,
                    )
        g.turn(cypress, -0.935, 0, [(0, 0.081), (1.31, 0.081)], 10)
        g.rod(reeds, (-0.94, 0, 1.234), (0.94, 0, 1.234), 0.081, 8)

    for i in range(15):
        for side in (-1, 1):
            if side > 0 and abs(i - 7) < 3:
                continue
            put(
                stone,
                "screen",
                "Split reed fence",
                (W + (i - 7) * 1.87, Y + side * 12.48, 0),
                screen,
                0 if side > 0 else pi,
            )
    for x, y in [(-9.57, -5.525), (9.489, 5.329), (-8.37, 4.29), (-2.88, -4.035)]:
        ground = Mesh()
        ground.ell(moss, 0, 0, 0, 1.15, 0.76, 0.178, 15)
        for i in range(5):
            ground.ell(
                rocks[i % 3],
                0.87 * cos(i * 2.4),
                0.589 * sin(i * 2.4),
                0,
                0.217,
                0.234,
                rng.uniform(0.13, 0.412),
                8,
            )
        ground.finish("Pine mound", stone, (W + x, Y + y, 0.056))
        put(
            stone,
            "pine",
            "Trained black pine",
            (W + x, Y + y, 0.035),
            cloud_pine,
            rng.uniform(-1, 1),
            (0.84, 0.84, 0.85),
        )
