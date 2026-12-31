"""Flowered tunnel, armillary and direction signs."""

from math import cos, pi, sin, tau

from craft import Mesh, bronze, gold, ivory, lamp, shade, teak
from garden_walks.chess import bench, plaza
from garden_walks.site import (
    Y,
    basalt,
    blade,
    bloom,
    curve,
    cypress,
    dial,
    flowers,
    label,
    leaf,
    marl,
    paths,
    pine,
    put,
    radial,
    rng,
    rose,
    rotate,
)
from mathutils import Vector


def archway(g):
    for s in (-1, 1):
        g.turn(basalt, 1.93 * s, 0, [(0, 0.237), (0.22, 0.241), (0.309, 0.17)], 8)
        g.turn(
            pine,
            1.93 * s,
            0,
            [
                (0.268, 0.128),
                (0.429, 0.141),
                (0.517, 0.093),
                (0.536, 0.069),
                (2.23, 0.057),
                (2.28, 0.124),
                (2.364, 0.141),
            ],
            12,
        )
        for z, r in [(0.513, 0.092), (1.873, 0.074), (2.33, 0.137)]:
            g.turn(bronze, 1.93 * s, 0, [(z, r), (z + 0.063, r)], 12)
    for r in [1.787, 2.02]:
        g.arch(pine, 0, 0, 2.345, r, r * 0.747, 0.041, 0.081, 42)
    for j in range(29):
        a = j * pi / 28
        g.rod(
            pine,
            (1.819 * cos(a), 0, 2.346 + 1.35 * sin(a)),
            (2.028 * cos(a), 0, 2.346 + 1.533 * sin(a)),
            0.019,
            6,
        )
        if j % 2 == 0:
            g.ell(bronze, 1.924 * cos(a), 0, 2.346 + 1.444 * sin(a), 0.057, 0.043, 0.057, 8)
    for side in (-1, 1):
        g.arch(pine, 1.585 * side, 0, 2.281, 0.267, 0.204, 0.029, 0.031, 16, 0, tau)
        g.arch(pine, 1.585 * side, 0, 2.281, 0.122, 0.123, 0.019, 0.038, 16, 0, tau)


def ramble(g, tint):
    # Retracing the stems and calyces separately lets each tendril stand out.
    for i in range(7):
        a = tau * i / 7
        p = radial(a, 0.19)
        pts = [p + radial(a + 0.29 * sin(j * 1.41), j * 0.048, 0.095 * j) for j in range(7)]
        curve(g, leaf[0], pts, 0.011, 5)
        for j, b in enumerate(pts[1:]):
            for s in (-1, 1):
                blade(g, rng.choice(leaf), b, a + s * (1.5 if j % 2 else 0.66), 0.164, 0.046, 0.062)
        top = pts[-1]
        m = rng.choice(tint)
        for j in range(13):
            a = j * 2.4
            r = 0.071 + 0.041 * j / 12
            v = top + radial(a, 0.011, 0.075 - j * 0.005)
            blade(g, m, v, a, r, r * 0.69, 0.014 + j * 0.002)
        g.ell(bloom[7], *top[:2], top.z + 0.091, 0.018, 0.018, 0.021, 6)


def roses():
    for i in range(10):
        x = 88 + 2.34 * i
        put(rose, "arc", "Trellis   /   trussed iron arch", (x, Y, 0), archway, pi / 2)
        if i % 3 == 0:
            lamp("Trellis   /   small lamp", rose, (x, Y, 3.14), 0, 67, (1, 0.64, 0.32), 0.25)
    g = Mesh()
    for s in [-1, 1]:
        for j in range(28):
            ang = j * pi / 27
            if s > 0 and j % 3 == 0:
                g.rod(
                    pine,
                    (87.982, 1.956 * cos(ang), 2.345 + 1.459 * sin(ang)),
                    (109.07, 1.956 * cos(ang), 2.345 + 1.459 * sin(ang)),
                    0.026,
                    7,
                )
            if j < 9:
                g.rod(
                    pine,
                    (87.982, 1.948 * s, 0.319 + j * 0.24),
                    (109.07, 1.948 * s, 0.319 + j * 0.24),
                    0.021,
                    7,
                )
        for j in range(43):
            x = 0.488 * j + 88
            g.rod(pine, (x, 1.948 * s, 0.168), (x, 1.948 * s, 2.36), 0.017, 6)
            flowers(x, Y + 2.34 * s, 0, j, 0.93)
            for k in range(6):
                if rng.random() < 0.34:
                    continue
                t = k * 0.394 + (0.18 if j % 2 else 0)
                o = put(
                    rose,
                    ("ramble", j % 4),
                    "Climbing roses",
                    (x, Y + 1.976 * s, t),
                    lambda b, s=s: ramble(b, bloom[:4] if s > 0 else bloom[:3]),
                    rng.random() * tau,
                )
                o.rotation_euler = (
                    s * rng.uniform(0.537, 1.14),
                    rng.uniform(-0.428, 0.429),
                    rng.uniform(-0.42, 0.42),
                )
        for j in range(9):
            x = 88.321 + 2.34 * j
            stem = [(x - 0.052, 1.933 * s, 0.1), (x + 0.127, 1.901 * s, 1.3)]
            stem.extend(
                (x + 0.074 * sin(k), s * 1.895 * cos(k * pi / 17), 2.31 + 1.351 * sin(k * pi / 17))
                for k in range(9)
            )
            curve(g, leaf[0], stem, 0.027, 7)
            for k in range(9):
                a = k * pi / 17
                if rng.random() < 0.34:
                    continue
                dx = rng.uniform(-0.46, 0.49)
                g.rod(leaf[0], stem[k + 2], (x + dx, s * 1.895 * cos(a), 2.31 + 1.351 * sin(a)), 0.023, 7)
                put(
                    rose,
                    ("ramble", k % 4),
                    "Festoons",
                    (x + dx, Y + s * 1.895 * cos(a), 2.31 + 1.351 * sin(a)),
                    lambda b: ramble(b, bloom[:4]),
                    rng.random() * tau,
                )
    g.finish("Climber   /   tension wires and braces", rose, (0, Y, 0))


def armillary():
    plaza(dial, "Rose compass   /   brick outer circle", 183, Y, 7.329, 0.084)
    g = Mesh()
    for i in range(16):
        a = i * tau / 16
        r = 5.674 if i % 4 == 0 else 4.148 if i % 2 == 0 else 3.184
        for s in (-1, 1):
            g.add(
                marl if s < 0 else bronze,
                [radial(a, 1.043, 0.091), radial(a + s * pi / 17, 2.135, 0.091), radial(a, r, 0.091)],
                [(0, 1, 2) if s < 0 else (0, 2, 1)],
            )
    g.turn(basalt, 0, 0, [(0.078, 1.254), (0.218, 1.256), (0.306, 1.185), (0.37, 0.99)], 12, smooth=False)
    g.turn(
        shade,
        0,
        0,
        [
            (0.362, 0.865),
            (0.427, 0.903),
            (0.506, 0.882),
            (0.546, 0.656),
            (0.592, 0.618),
            (0.697, 0.535),
            (1.125, 0.462),
            (1.268, 0.597),
            (1.346, 0.659),
            (1.398, 0.654),
        ],
        24,
    )
    g.turn(bronze, 0, 0, [(0.529, 0.707), (0.576, 0.704)], 24)
    g.turn(bronze, 0, 0, [(1.372, 0.681), (1.443, 0.718), (1.489, 0.655)], 24)
    g.turn(
        pine,
        0,
        0,
        [(1.487, 0.643), (1.545, 0.667), (1.561, 0.524), (1.662, 0.343), (1.784, 0.113), (1.811, 0.067)],
        36,
    )
    center = (0, 0, 2.903)
    g.ell(gold, *center, 0.292, 0.292, 0.294, 28)
    for i, (a, b, r, w, color) in enumerate(
        [
            (0, 0, 1.128, 0.083, pine),
            (0, pi / 2, 1.074, 0.035, bronze),
            (0.61, 0, 1.014, 0.035, bronze),
            (1.01, 0, 1.18, 0.064, gold),
            (1.33, 0.38, 1.026, 0.03, gold),
            (-0.44, 0.48, 0.947, 0.031, pine),
        ]
    ):
        k = len(g.v)
        g.arch(color, 0, 0, center[2], r, r, w, 0.062 if i != 3 else 0.154, 72, 0, tau)
        if i == 3:
            for j in range(120):
                theta = tau * j / 120
                g.box(
                    pine,
                    (r + 0.062) * cos(theta),
                    0,
                    center[2] + (r + 0.062) * sin(theta),
                    0.014,
                    0.133 if not j % 5 else 0.068,
                    0.012,
                )
        rotate(g, k, center, (a, 0, b))
    axis = Vector((0.01, 0.789, 0.615)).normalized()
    p = Vector(center)
    g.rod(bronze, p - axis * 1.76, p + axis * 1.76, 0.052, 14)
    g.rod(gold, p + axis * 1.605, p + axis * 2.011, 0.166, 12, 0.003)
    g.ell(bronze, *(p - axis * 1.715), 0.169, 0.169, 0.169, 14)
    g.finish("Brass armillary and inlaid compass", dial, (183, Y, 0))
    for i, ch in enumerate("ENWS"):
        a = i * tau / 4
        label(dial, ch, (183 + 6.021 * cos(a), Y + 6.021 * sin(a), 0.086), 0.43, pine, (0, 0, 0))
    for i in range(32):
        a = tau * i / 32
        if abs(sin(a)) > 0.36:
            flowers(183 + 8.889 * cos(a), Y + 8.889 * sin(a), 1, i, 1.53)
        if i % 4 == 2:
            put(
                dial,
                "seat",
                "Park bench",
                (183 + 6.185 * cos(a), Y + 6.185 * sin(a), 0.055),
                bench,
                a - pi / 2,
                bevel=0.004,
            )


def directions():
    for s, x, name in [(-1, -93, "STONE  GARDEN"), (1, 35, "CHESS  GARDEN")]:
        for i, word in enumerate((name, "GARDEN  WALK", "RESIDENCES")):
            g = Mesh()
            for h in (-1, 1):
                g.turn(basalt, h * 0.741, 0, [(0, 0.105), (0.169, 0.104), (0.205, 0.076)], 8)
                g.box(teak, h * 0.741, 0, 0.685, 0.096, 0.107, 1.161)
                g.box(bronze, h * 0.741, 0, 1.257, 0.123, 0.138, 0.055)
            g.box(cypress, 0, 0, 0.941, 1.732, 0.169, 0.511)
            g.box(pine, 0, -0.089, 0.941, 1.667, 0.017, 0.45)
            for h in (-1, 1):
                for j in (-1, 1):
                    g.rod(
                        gold,
                        (0.776 * h, -0.121, 0.941 + 0.173 * j),
                        (0.776 * h, -0.094, 0.941 + 0.173 * j),
                        0.014,
                        9,
                    )
            g.box(teak, 0, 0, 1.219, 1.83, 0.217, 0.076)
            g.box(bronze, 0, -0.104, 0.929, 1.245, 0.011, 0.007)
            y = Y + 2.12
            xx, yy, a = [(x, y, -s * pi / 2), (x, y + 32, -s * pi / 2), (x, y - 32, s * pi / 2)][i]
            g.finish("Direction board   /   " + word, paths, (xx, yy, 0), a, 0.009)
            label(paths, word, (xx + 0.106 * sin(a), yy - 0.106 * cos(a), 1.027), 0.129, gold, (pi / 2, 0, a))
            label(
                paths,
                ("W E S T" if s < 0 else "E A S T") + "    /    T R A C E N",
                (xx + 0.106 * sin(a), yy - 0.106 * cos(a), 0.822),
                0.063,
                ivory,
                (pi / 2, 0, a),
            )
