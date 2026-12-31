"""Horseshoe arcade, court paving, lamp standards, picnic and reading gardens."""

from itertools import pairwise
from math import asin, atan2, cos, pi, sin, sqrt, tau
from random import Random

from craft import (
    Mesh,
    bronze,
    bulb,
    collection,
    gold,
    instance,
    iron,
    ivory,
    lamp,
    mat,
    navy,
    oak,
    paving,
    roof,
    seam,
    shade,
    tile,
    trim,
)
from joinery import Form
from mathutils import Vector
from teaching.school import fanwall

court = collection("04   /   Fountain gardens")
walk = collection("01   /   Blue arcade", court)
flags = collection("02   /   Stone paths", court)
seats = collection("03   /   Picnic lawns", court)
garden_lights = collection("04   /   Ironwork and lamps", court)
grasses = collection("05   /   Lawn details", court)
ashlar = mat(
    "Arcade • bush-hammered stone", "bcb49f", grain=7, other="d0c8b5", bump=0.012
)
wood = mat("Bench • honey oak", "cc8749", 0.49, grain=3, other="daa45f", bump=0.004)
frame = mat("Bench • cast alloy", "626769", 0.46, 0.43)
kerb = mat("Garden • dressed kerb", "e4decf", 0.8, grain=5, other="cac9bb", bump=0.008)
tan = mat("Arcade • rift-cut oak", "936847", 0.64, grain=6, other="c0925d", bump=0.004)


def arch_path():
    # A single tangent path with shared pier positions between adjoining bays.
    r = 19
    opening = asin(3.39 / r)
    pts = []
    for k in range(7):
        a = opening + (pi / 2 - opening) * k / 6
        pts.append((r * sin(a), 79 - r * cos(a), a))
    pts += [
        (19, y, pi / 2)
        for y in [83, 87.99, 92.4, 96.81, 101.22, 105.63, 110.04, 114.63]
    ]
    # One continuous path from west school connection through to east wing.
    return [(-x, y, -a) for x, y, a in reversed(pts)] + pts


def offset(p, d):
    x, y, a = p
    return (x - sin(a) * d, y + cos(a) * d)


def ribbon(g, m, coords, a, b, z1, z2, lift=0, *, edge=0):
    section = [(a, z1), (b, z1 + lift)]
    if edge:
        section.extend([(b, z2 + lift - edge), (b - edge, z2 + lift), (a + edge, z2), (a, z2 - edge)])
    else:
        section.extend([(b, z2 + lift), (a, z2)])
    n = len(section)
    vv = [(*offset(p, d), z) for p in coords for d, z in section]
    fs = [
        (j + i, j + (i + 1) % n, j + n + (i + 1) % n, j + n + i)
        for j in range(0, len(vv) - n, n)
        for i in range(n)
    ]
    g.add(m, vv, fs + [tuple(reversed(range(n))), tuple(range(len(vv) - n, len(vv)))])


def walkway():
    points = arch_path()
    rim = Mesh()
    fine = []
    for i, (p, q) in enumerate(pairwise(points)):
        fine.append(p)
        if p[2] != q[2] and p[0] * q[0] > 0:
            for j in range(1, 8):
                a = p[2] + (q[2] - p[2]) * j / 8
                fine.append((19 * sin(a), 79 - 19 * cos(a), a))
    fine.append(points[-1])
    ribbon(rim, ivory, fine, -1.98, 1.98, 4.39, 4.54)
    ribbon(rim, tan, fine, -1.43, 1.43, 4.37, 4.395)
    for side in (-1, 1):
        edge = 2.017 * side
        ribbon(rim, navy, fine, *sorted([edge, edge - 0.16 * side]), 4.445, 4.635)
        ribbon(rim, seam, fine, *sorted([edge, edge + 0.044 * side]), 4.601, 4.715)
        if side == 1:
            ribbon(rim, roof, fine, 0, 2.01, 5.01, 5.103, -0.47)
        else:
            ribbon(rim, roof, fine, -2.01, 0, 4.54, 4.633, 0.47)
    ribbon(rim, seam, fine, -0.081, 0.081, 5.056, 5.154)
    for d in [-1.07, -0.68, 0, 0.68, 1.07]:
        ribbon(rim, oak, fine, d - 0.026, d + 0.026, 4.328, 4.37)
    rim.finish("Continuous roof   /   standing seams, gutters and boarded soffit", walk)
    pillar = Mesh()
    pillar.box(shade, 0, 0, 1.46, 0.66, 0.66, 2.92)
    for i in range(6):
        pillar.box(ashlar, 0, 0, 0.47 + i * 0.389, 0.746, 0.746, 0.362)
    pillar.box(ivory, 0, 0, 3.38, 0.62, 0.63, 1.974)
    for z, w, h, m in [
        (0.16, 0.92, 0.27, shade),
        (0.32, 0.813, 0.1, ivory),
        (2.69, 0.82, 0.115, ivory),
        (2.805, 0.91, 0.145, ivory),
        (2.92, 0.99, 0.079, trim),
        (3.03, 0.81, 0.16, ivory),
    ]:
        pillar.box(m, 0, 0, z, w, w, h)
    proto = None
    for idx, p in enumerate(points):
        for d in [-1.44, 1.44]:
            pos = (*offset(p, d), 0)
            if proto is None:
                proto = pillar.finish("Rusticated pier", walk, pos, p[2], 0.02)
            else:
                instance(proto, "Rusticated pier", pos, p[2])
    ribs = Mesh()
    for idx, (p, q) in enumerate(pairwise(points)):
        portal = p[0] * q[0] < 0
        for row in [-1.44, 1.44]:
            x, y = offset(p, row)
            u, v = offset(q, row)
            theta = atan2(v - y, u - x)
            half = sqrt((u - x) ** 2 + (v - y) ** 2) / 2
            r = half - 0.255
            cap = 1.14 if portal else min(1.06, r * 0.63)
            g = Mesh()
            fanwall(g, 0, 2.948, r, cap, 4.442, ivory, 0, 0.48)
            g.arch(shade, 0, 0, 2.942, r - 0.025, cap - 0.025, 0.16, 0.59, 24)
            g.arch(trim, 0, 0, 2.942, r + 0.121, cap + 0.121, 0.062, 0.65, 24)
            g.box(ivory, 0, 0, 3.016 + cap, 0.214, 0.746, 0.28)
            for s in [-1, 1]:
                g.box(ivory, s * (half - 0.109), 0, 3.777, 0.322, 0.5, 1.29)
            g.finish(
                "Avenue portal" if portal else "Cloister arch",
                walk,
                ((x + u) / 2, (y + v) / 2, 0),
                theta,
                0.009,
            )
        for j in range(6 if portal else 4):
            k = 6 if portal else 4
            t = j / k
            a = p[2] * (1 - t) + q[2] * t
            if p[2] != q[2] and not portal:
                pt = (19 * sin(a), 79 - 19 * cos(a), a)
            else:
                pt = (p[0] * (1 - t) + q[0] * t, p[1] * (1 - t) + q[1] * t, a)
            for s in [-1, 1]:
                ribs.rod(
                    seam, (*offset(pt, 0), 5.099), (*offset(pt, s * 2), 4.64), 0.016, 6
                )
        if idx % 2 == 0:
            z = 4.32
            ribs.box(iron, p[0], p[1], z, 0.51, 0.51, 0.079, p[2])
            ribs.box(bulb, p[0], p[1], z - 0.07, 0.45, 0.45, 0.082, p[2])
            lamp(
                "Cloister downlight",
                garden_lights,
                (p[0], p[1], 4.2),
                0,
                64,
                (1, 0.775, 0.47),
                0.42,
                "AREA",
            )
    ribs.finish("Blue arcade   /   seams and flush lanterns", walk)
    base = Mesh()
    ribbon(base, tile, fine, -2, 2, 0.016, 0.046)
    for d in (-2, 2):
        ribbon(base, kerb, fine, d - 0.075, d + 0.075, 0.017, 0.065)
    base.finish("Arcade   /   flagged undercroft", flags)


def paths():
    g = Mesh()
    g.slab(paving, -5.15, 5.15, 58, 111, -0.026, 0.04)
    for s in [-1, 1]:
        g.slab(paving, s * 5.15, s * 47, 85.0, 89, -0.03, 0.04)
        g.slab(paving, s * 6.4, s * 18.4, 110.03, 114.1, -0.031, 0.041)
        g.slab(paving, s * 18.4, s * 36.4, 110.03, 116.1, -0.03, 0.042)
        g.slab(paving, s * 5.15, s * 6.4, 110.03, 111, -0.033, 0.04)
        g.slab(tile, s * 5.15, s * 11.31, 58, 60.39, -0.034, 0.041)
        for x in [5.17]:
            for ya, yb in [(62.39, 80.65), (93.35, 110.03)]:
                for i in range(round(yb - ya)):
                    d = (yb - ya) / round(yb - ya)
                    g.box(
                        kerb, s * x, ya + d * (i + 0.5), 0.029, 0.139, d - 0.006, 0.111
                    )
        for y in (84.984, 89.016):
            for i in range(38):
                g.box(kerb, s * (8.1 + i + 0.5), y, 0.026, 0.993, 0.145, 0.099)
    g.turn(paving, 0, 87, [(-0.018, 8.32), (0.043, 8.32)], 144, smooth=False)
    for i in range(4):
        a = i * pi / 2
        x0, x1 = (0.3, 0.872) if i % 2 == 0 else (0.71, 1.27)
        arc = [
            (8.32 * cos(a + t), 87 + 8.32 * sin(a + t), a + t + pi / 2)
            for t in [x0 + (x1 - x0) * j / 18 for j in range(19)]
        ]
        ribbon(g, kerb, arc, -0.07, 0.07, -0.01, 0.089, edge=0.012)
    g.slab(ivory, -6.43, 6.43, 111, 114.75, -0.09, 0.12)
    g.slab(shade, -6.43, 6.43, 110.58, 111, -0.08, 0.08)
    g.finish("Sandstone   /   crossed walks, fountain apron and entry", flags)


def lights():
    g = Mesh()
    g.turn(
        iron,
        0,
        0,
        [
            (0, 0.204),
            (0.012, 0.209),
            (0.048, 0.209),
            (0.063, 0.201),
            (0.102, 0.173),
            (0.159, 0.159),
            (0.227, 0.156),
            (0.247, 0.147),
            (0.272, 0.128),
            (0.31, 0.121),
            (0.772, 0.113),
            (0.814, 0.116),
            (0.908, 0.154),
            (0.99, 0.105),
            (1.036, 0.075),
            (3.32, 0.045),
            (3.446, 0.084),
            (3.51, 0.14),
            (3.59, 0.16),
        ],
        24,
        flat_caps=True,
    )
    # A rolled bronze bead on the cast shaft, with a flat undersurface.
    for z, r in [
        (0.12, 0.18),
        (0.92, 0.15),
        (0.98, 0.128),
        (3.46, 0.106),
        (3.572, 0.167),
    ]:
        g.turn(
            bronze, 0, 0,
            [(z, r - 0.006), (z + 0.006, r), (z + 0.021, r), (z + 0.027, r - 0.006)],
            20, flat_caps=True,
        )
    g.turn(bulb, 0, 0, [(3.59, 0.145), (4.032, 0.241)], 6, smooth=False)
    for i in range(6):
        x, y = cos(tau * i / 6), sin(tau * i / 6)
        g.rod(
            iron, (0.142 * x, 0.142 * y, 3.586), (0.253 * x, 0.253 * y, 4.05), 0.015, 8, flat_caps=True
        )
    g.turn(
        iron,
        0,
        0,
        [(4.023, 0.271), (4.054, 0.311), (4.078, 0.312), (4.092, 0.295),
         (4.194, 0.121), (4.238, 0.067), (4.281, 0.031)],
        6,
        smooth=False,
    )
    g.turn(bronze, 0, 0, [(4.053, 0.315), (4.069, 0.316)], 6, smooth=False)
    g.turn(gold, 0, 0, [(4.246, 0.064), (4.257, 0.067), (4.273, 0.051)], 12, flat_caps=True)
    g.ell(gold, 0, 0, 4.295, 0.054, 0.054, 0.081, 12)
    post = None
    for s in (-1, 1):
        for x, y in [
            (5.58, 72.23),
            (5.58, 79.32),
            (6.11, 92.75),
            (5.58, 100.7),
            (5.58, 108.1),
            (15.04, 84.5),
            (28.5, 89.48),
            (38.6, 84.47),
        ]:
            if post is None:
                post = g.finish(
                    "Hexagonal garden light", garden_lights, (s * x, y, 0)
                )
            else:
                instance(post, "Hexagonal garden light", (s * x, y, 0))
            lamp(
                "Lamplight",
                garden_lights,
                (s * (x - 0.29), y, 3.68),
                0,
                135,
                (1, 0.72, 0.415),
                0.39,
            )
    for i in range(6):
        a = i * pi / 3
        lamp(
            "Font   /   underwater light",
            garden_lights,
            (cos(a) * 3, 87 + sin(a) * 3, 0.28),
            0,
            29,
            (0.56, 0.82, 1),
            0.176,
        )

    for s in [-1, 1]:
        up = lamp(
            "Fountain   /   sculpture light",
            garden_lights,
            (2.33 * s, 84.61, 0.34),
            0,
            132,
            (0.718, 0.911, 1),
            0.156,
            "SPOT",
        )
        up.data.spot_size = 0.89
        up.data.spot_blend = 0.69
        up.rotation_euler = (
            Vector((-s * 2.33, 2.39, 2.917)).to_track_quat("-Z", "Y").to_euler()
        )


def slat(g, y, z, length, depth, height):
    # Shape the timber before installing the pins. A single quad per
    # broad cap keeps the collision surface free of corner triangles.
    profile = [(0, 0.005), (0.005, 0), (height - 0.009, 0), (height - 0.003, 0.003), (height, 0.009)]
    g.skin(wood, [
        [(a * (length / 2 - inset), y + b * (depth / 2 - inset), z - height / 2 + dz)
         for a, b in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
        for dz, inset in profile
    ], smooth=False)


def furnishings():
    g = Form()
    for i in range(4):
        y = (i - 1.5) * 0.116
        slat(g, y, 0.474, 2.19, 0.111, 0.065)
        for s in (-1, 1):
            # Recessed brass washer with a slotted stainless fastener.
            g.turn(bronze, s * 0.835, y, [(0.505, 0.016), (0.507, 0.015)], 12, flat_caps=True, caps=(False, True))
            g.turn(iron, s * 0.835, y, [(0.507, 0.011), (0.51, 0.01)], 10, flat_caps=True, caps=(False, True))
            g.box(navy, s * 0.835, y, 0.5101, 0.014, 0.0022, 0.0003, 3 * y + s)
    for s in (-1, 1):
        g.rounded(frame, s * 0.835, 0, 0.41325, 0.082, 0.455, 0.0565, 0.022, 0.006, 2)
        for t in (-1, 1):
            g.skin(frame, [
                [(s * 0.835 + r * cos(i * pi / 4), t * 0.15 + r * sin(i * pi / 4), z)
                 for i in range(8)]
                for z, r in [(0.082, 0.038), (0.097, 0.038), (0.117, 0.032),
                             (0.338, 0.027), (0.367, 0.036), (0.385, 0.036)]
            ], caps=False)
        g.rounded(frame, s * 0.835, 0, 0.041, 0.088, 0.432, 0.082, 0.021, 0.006, 2)
        for t in (-1, 1):
            g.turn(
                iron,
                s * 0.835,
                0.044 * t,
                [(0.082, 0.023), (0.088, 0.023), (0.094, 0.016)],
                8, flat_caps=True, caps=(False, True),
            )
            g.rod(
                frame, (s * 0.833, 0.156 * t, 0.164), (s * 0.833, 0, 0.383), 0.013, 8, flat_caps=True
            )
    g.box(frame, 0, 0, 0.358, 1.66, 0.049, 0.066)
    bench = g.finish(
        "Oak slats   /   reading bench", seats, (5.56, 69, 0.013), pi / 2
    )
    # Keep all 36 benches linked. Only the 12 reading seats have raised footings.
    plates = Mesh()
    for s in [-1, 1]:
        for y in [64.46, 69, 74.42, 76.74, 97.26, 104.36]:
            height = 0.013 if s > 0 and y == 69 else 0.012
            for dy in (-0.835, 0.835):
                plates.box(frame, s * 5.56, y + dy, height / 2, 0.445, 0.11, height)
            if s < 0 or y != 69:
                instance(
                    bench, "Oak slats   /   reading bench", (s * 5.56, y, 0.012), pi / 2
                )
    plates.finish("Oak slats   /   reading garden anchor plates", seats)
    g = Form()
    for j in range(7):
        slat(g, (j - 3) * 0.137, 0.78, 2.42, 0.132, 0.076)
    for s in [-1, 1]:
        g.rounded(frame, s * 0.825, 0, 0.704, 0.106, 0.915, 0.078, 0.02, 0.007, 2)
        g.rod(bronze, (s * 0.705, 0, 0.382), (s * 0.944, 0, 0.382), 0.026, 12)
        g.rod(iron, (s * 0.936, 0, 0.382), (s * 0.956, 0, 0.382), 0.037, 6, flat_caps=True)
        for t in [-1, 1]:
            x = s * (0.825 + t * 0.05)
            g.rod(frame, (x, -t * 0.337, 0.038), (x, t * 0.33, 0.716), 0.049, 10, flat_caps=True)
            g.rounded(iron, x, -t * 0.337, 0.018, 0.13, 0.166, 0.036, 0.018, 0.004, 2)
        for j in range(7):
            g.turn(
                iron, s * 0.825, (j - 3) * 0.137, [(0.815, 0.013), (0.82, 0.011)], 10, flat_caps=True, caps=(False, True)
            )
    g.rod(frame, (-0.81, 0, 0.382), (0.81, 0, 0.382), 0.035, 12)
    proto = g.finish("Picnic table • trestles", seats, (10.35, 79.65, 0))
    for s in [-1, 1]:
        for x, y in [
            (10.35, 79.65),
            (12.81, 81.46),
            (13.64, 99.33),
            (10.2, 101.35),
            (10.39, 70.39),
            (30.41, 95.1),
        ]:
            if s < 0 or y != 79.65:
                instance(proto, "Picnic table • trestles", (s * x, y, 0))
            for j in [-1, 1]:
                instance(
                    bench, "Oak slats   /   picnic bench", (s * x, y + j * 0.814, 0)
                )


def meadow():
    rng = Random(1689)
    blades = [
        mat("Soft fescue • " + str(k), v, 0.82)
        for k, v in enumerate(["6c9d32", "487526", "98bf48", "97b14d", "bbd563"])
    ]
    variants = []
    for j in range(4):
        g = Mesh()
        for i in range(1550):
            x, y = rng.uniform(-0.49, 0.49), rng.uniform(-0.49, 0.49)
            a = rng.random() * tau
            h = rng.uniform(0.021, 0.083)
            w = rng.uniform(0.003, 0.01)
            dx, dy = cos(a) * w, sin(a) * w
            g.add(
                rng.choice(blades),
                [
                    (x - dx, y - dy, 0),
                    (x + dx, y + dy, 0),
                    (x + dx - 1.8 * dy, y + dy + 1.8 * dx, h * 0.69),
                    (x - dx - 1.8 * dy, y - dy + 1.8 * dx, h * 0.69),
                    (x - 4 * dy, y + 4 * dx, h),
                ],
                [(0, 1, 2, 3), (3, 2, 4)],
            )
        variants.append(
            g.finish("Fine grass   /   hand-mown edge", grasses, (6 + j, 66, 0))
        )
    for s in [-1, 1]:
        for y in range(65, 109):
            if 84 <= y <= 90:
                continue
            for i in range(10):
                if s == 1 and y == 66 and i < 4:
                    continue
                x = i + 6
                if x * x + (y - 87) ** 2 < 9**2 or (
                    y < 76 and x * x + (y - 79) ** 2 > 16**2
                ):
                    continue
                instance(
                    rng.choice(variants),
                    "Fine grass   /   court",
                    (s * (x - 0.19), y, 0),
                    rng.randrange(4) * pi / 2,
                    scale=(1, 1, rng.uniform(0.63, 1.17)),
                )


walkway()
paths()
lights()
furnishings()
meadow()
