"""Club-room materials, concert piano, drapes and rehearsal arrangements."""

from math import cos, pi, sin, tau

from craft import gold, iron, mat
from joinery import bezier, brass, chair, ink, paper
from school_clubs.music import ink_mark, pedal
from teaching.atelier import (
    Detail,
    birch,
    graphite,
    honey,
    pecan,
    planter,
    porcelain,
    vellum,
)

lacquer = mat("Concert grand • piano black", "17171e", 0.178, 0.24)
velour = mat(
    "Auditorium • bordeaux", "762f41", 0.81, grain=82, other="962d37", bump=0.00024
)
fabric = mat(
    "Gallery • warm linen", "eac493", 0.71, grain=39, other="f5d9b6", bump=0.00016
)
blue = mat("Signal • monitor", "466a8b", 0.22, 0.17, glow=0.41)
mirror = mat("Gallery • plate mirror", "e2ebec", 0.052, 1)


def grand():
    g = Detail()
    # Curving bent rim and the exposed harp under a short prop.
    outline = (
        [(-0.801, -0.586), (0.801, -0.586), (0.801, -0.148)]
        + bezier((0.801, -0.118), (0.782, 0.633), (0.018, 0.518), (0.007, 1.251), 19)
        + bezier((0.007, 1.27), (-0.013, 1.732), (-0.779, 1.691), (-0.801, 1.332), 18)
    )

    def body(m, base, height, r, slope=0):
        g.skin(
            m,
            [
                [
                    (x * r, y * r, base + offset + slope * (x + 0.798))
                    for x, y in outline
                ]
                for offset in (0, height)
            ],
        )

    body(lacquer, 0.635, 0.263, 1)
    body(pecan, 0.899, 0.023, 0.968)
    body(brass, 0.922, 0.012, 0.926)
    for j in range(77):
        x = -0.702 + 0.018 * j
        stop = 1.325 if x < -0.12 else 0.374 if x < 0.573 else 0.128
        g.rod(gold, (x, -0.424, 0.945), (x, stop, 0.945), 0.0025, 5)
    for x in [-0.653, -0.191, 0.278, 0.611]:
        g.rod(
            brass, (x, -0.412, 0.944), (x, 1.32 if x < 0 else 0.351, 0.948), 0.022, 10
        )
    # Leave the music desk in front of the lid. The prop seats inside
    # the curved rim, between the two treble braces of the cast plate.
    lid = [(x, max(y, -0.46)) for x, y in outline]
    g.skin(
        lacquer,
        [
            [(x * size, y * size, z + 0.421 * (x * size + 0.798)) for x, y in lid]
            for size, z in ((1.014, 1.003), (1.024, 1.009), (1.024, 1.044), (1.014, 1.05))
        ],
        smooth=False,
    )
    for y in (-0.284, 0.439, 1.162):
        g.rounded(brass, -0.785, y, 0.948, 0.036, 0.113, 0.107, 0.008, 0.003, 1)
        g.rod(gold, (-0.782, y - 0.074, 1.002), (-0.782, y + 0.074, 1.002), 0.018, 10, flat_caps=True)
    g.turn(brass, 0.237, 0.193, [(0.934, 0.047), (0.954, 0.047), (0.969, 0.026)], 12, flat_caps=True)
    g.rod(pecan, (0.237, 0.193, 0.953), (0.564, 0.125, 1.581), 0.022, 12, 0.016)
    g.rod(brass, (0.553, 0.127, 1.559), (0.565, 0.125, 1.584), 0.024, 12, 0.035, flat_caps=True)
    g.rounded(lacquer, 0, -0.748, 0.681, 1.6, 0.381, 0.091, 0.026, 0.007, 2)
    g.rod(brass, (-0.742, -0.938, 0.698), (0.742, -0.938, 0.698), 0.003, 8)
    for s in [-1, 1]:
        g.rounded(lacquer, s * 0.751, -0.747, 0.76, 0.103, 0.387, 0.183, 0.025, 0.007)
    for i in range(52):
        x = (i - 25.5) * 0.0267
        g.box(porcelain, x, -0.801, 0.758, 0.02588, 0.238, 0.055)
        if i % 7 not in (1, 4) and i < 51:
            g.rounded(
                lacquer, x + 0.013, -0.755, 0.798, 0.018, 0.146, 0.042, 0.004, 0.002, 1
            )
    g.box(velour, 0, -0.674, 0.769, 1.413, 0.028, 0.045)
    g.face(lacquer, 0, -0.629, 0.927, 1.578, 0.299, 0.075, 0.021)
    g.sign(gold, "T R A C E N", 0, -0.668, 0.899, 0.261, 0.037)
    g.rod(brass, (-0.764, -0.668, 0.826), (0.764, -0.668, 0.826), 0.004, 8)
    g.face(lacquer, 0, -0.523, 1.219, 0.81, 0.389, 0.039, 0.033)
    g.rounded(pecan, 0, -0.588, 1.047, 0.834, 0.161, 0.035, 0.016, 0.005, 2)
    g.rod(brass, (-0.404, -0.665, 1.064), (0.404, -0.665, 1.064), 0.007, 10, flat_caps=True)
    for s in (-1, 1):
        # A fluted brass inlay on either end of the music desk.
        for j in range(3):
            x = s * (0.318 + j * 0.027)
            h = 0.103 + (j == 1) * 0.034
            g.rod(brass, (x, -0.543, 1.232 - h), (x, -0.543, 1.232 + h), 0.004, 8)
            for side in (-1, 1):
                g.ell(gold, x, -0.544, 1.232 + side * h, 0.008, 0.004, 0.013, 6)
        g.box(paper, s * 0.144, -0.549, 1.2355, 0.284, 0.012, 0.342)
        for k in range(6):
            for n in range(5):
                ink_mark(g, ink, 0.144 * s, -0.5554, 1.108 + k * 0.047 + 0.004 * n, 0.239, 0.001)
            for j in range(9):
                ink_mark(
                    g, ink, s * 0.144 + (j - 4) * 0.026, -0.5558,
                    1.112 + k * 0.047 + 0.004 * ((k + j) % 4), 0.006, 0.005,
                )
    for x, y in ((-0.681, -0.575), (0.681, -0.575), (-0.43, 1.311)):
        g.frustum(lacquer, x, y, 0.122, 0.672, 0.082, 0.082, 0.146, 0.146)
        g.turn(brass, x, y, [(0.085, 0.046), (0.145, 0.067), (0.189, 0.059)], 12)
        g.rod(iron, (x - 0.038, y, 0.054), (x + 0.038, y, 0.054), 0.054, 12)
    for s in [-1, 1]:
        g.rod(pecan, (s * 0.136, -0.598, 0.139), (s * 0.121, -0.511, 0.688), 0.024)
    g.rounded(lacquer, 0, -0.576, 0.168, 0.354, 0.122, 0.074, 0.019, 0.007, 2)
    for j in (-1, 0, 1):
        x = j * 0.077
        g.turn(brass, x, -0.558, [(0.204, 0.014), (0.225, 0.009), (0.633, 0.006), (0.64, 0.013)], 8)
        g.rod(brass, (x, -0.636, 0.162), (x, -0.641, 0.162), 0.024, 12, flat_caps=True)
        pedal(g, brass, x, (-0.63, 0.164), (-0.788, 0.105))
    return g


def music_stand():
    g = Detail()
    for j in range(3):
        a = tau * j / 3
        g.rod(iron, (0, 0, 0.273), (0.294 * cos(a), 0.294 * sin(a), 0.026), 0.012)
        g.ell(graphite, 0.294 * cos(a), 0.294 * sin(a), 0.017, 0.025, 0.025, 0.017, 6)
    g.turn(
        iron, 0, 0, [(0.133, 0.021), (0.805, 0.021), (0.81, 0.013), (1.055, 0.013)], 10
    )
    k = len(g.v)
    g.face(iron, 0, 0, 0, 0.517, 0.357, 0.019)
    g.box(iron, 0, -0.021, -0.177, 0.541, 0.079, 0.023)
    g.rod(iron, (-0.27, -0.058, -0.166), (0.27, -0.058, -0.166), 0.007, 8, flat_caps=True)

    # Two facets per page. Split long ink strokes at the same crease so the
    # markings follow the paper without a box around each printed line.
    def surface(x):
        return -0.019 + 0.004 * abs(x) / 0.1145

    def stroke(center, x0, x1, z, h, offset):
        coords = (x0, 0, x1) if x0 < 0 < x1 else (x0, x1)
        points = [(center + x, surface(x) - offset, z + t) for x in coords for t in (0, h)]
        g.add(ink, points, [(i, i + 2, i + 3, i + 1) for i in range(0, len(points) - 2, 2)])

    for center in (-0.119, 0.119):
        g.skin(
            paper,
            [
                [
                    (center + x, surface(x), -0.1655),
                    (center + x, -0.0095, -0.1655),
                    (center + x, -0.0095, 0.145),
                    (center + x, surface(x), 0.145),
                ]
                for x in (-0.1145, 0, 0.1145)
            ],
            smooth=False,
        )
        for i in range(5):
            for j in range(5):
                stroke(center, -0.094, 0.094, 0.106 - i * 0.049 - j * 0.004, 0.001, 0.0005)
            for j in range(6):
                x = 0.027 * (j - 3)
                height = 0.011 + (j % 3) * 0.005
                stroke(center, x, x + 0.003, 0.101 - i * 0.049 - height / 2, height, 0.0009)
    g.transform(k, lambda x, y, z: (x, y + 0.046 + z * 0.424, z * 0.907 + 1.158))
    return g


def drapes():
    g = Detail()
    vs = []
    for i in range(211):
        for j in range(7):
            u = i / 210
            v = j / 6
            vs.append(
                (
                    (u - 0.5) * 7.306,
                    (0.097 + 0.033 * v) * sin(72 * pi * u + 0.23 * sin(16 * u + v * 4))
                    + 0.041 * sin(17 * u),
                    0.043 + v * 3.759 + 0.04 * cos(72 * pi * u) * (1 - v),
                )
            )
    g.add(
        velour,
        vs,
        [
            (q, q + 1, q + 8, q + 7)
            for i in range(210)
            for j in range(6)
            for q in [7 * i + j]
        ],
        True,
    )
    g.pipe(brass, vs[0::7], 0.012, 6)
    g.box(pecan, 0, 0.03, 3.838, 7.453, 0.427, 0.194)
    g.box(gold, 0, -0.191, 3.786, 7.462, 0.014, 0.017)
    return g


def diffuser():
    g = Detail()
    g.box(graphite, 0, 0.018, 0, 1.573, 0.054, 2.42)
    for j in range(19):
        g.box(
            honey if j % 3 else birch,
            (j - 9) * 0.079,
            -0.032,
            0,
            0.056,
            0.088 + 0.057 * cos(j),
            2.384,
        )
    return g


def music(r, concert):
    r.place("Curtain   /   concert velour", drapes, 0, 4.722, 0.022, key="velour")
    r.place(
        "Grand piano   /   88 keys and score",
        grand,
        1.081 if concert else 0.051,
        2.314,
        0.0196,
        a=-0.44 if concert else -0.183,
        key="piano",
    )
    g = Detail()
    g.rounded(lacquer, 0, 0, 0.418, 0.948, 0.442, 0.098, 0.026, 0.008)
    g.rounded(velour, 0, 0, 0.502, 0.913, 0.431, 0.074, 0.051, 0.029)
    g.rounded(pecan, 0, 0, 0.469, 0.919, 0.436, 0.009, 0.043, 0.004, 2)
    for side in (-1, 1):
        g.rod(brass, (side * 0.472, 0, 0.419), (side * 0.474, 0, 0.419), 0.028, 14, flat_caps=True)
    for x in [-0.39, 0.39]:
        for y in [-0.153, 0.153]:
            g.turn(
                lacquer,
                x,
                y,
                [
                    (0, 0.026),
                    (0.064, 0.04),
                    (0.249, 0.023),
                    (0.349, 0.054),
                    (0.409, 0.047),
                ],
                12,
            )
    r.place(
        "Keyboard bench",
        g,
        0.47 if concert else -0.19,
        1.057 if concert else 0.992,
        0.0196,
        a=-0.44 if concert else -0.183,
        key="piano-seat",
    )
    for x in [-3.06, 3.06]:
        r.place("Ficus", planter, x, 3.778, key="fern")
    for j in range(3):
        for i in range(4 if concert else 3):
            x = (i - 1.5) * 1.27 if concert else (i - 1) * 1.817
            y = -1.66 - 1.243 * j
            a = -0.092 * x
            r.place("Recital seat", chair, x, y, 0.009, pi / 2 - a, key="recital")
            if not concert:
                r.place(
                    "Rehearsal   /   score on stand",
                    music_stand,
                    x + sin(a) * 0.556,
                    y + 0.507,
                    0.009,
                    pi - a,
                    key="score",
                )
    for i in range(3):
        r.place(
            "Acoustic diffuser",
            diffuser,
            -3.798,
            0.15 - i * 1.87,
            1.643,
            pi / 2,
            key="slats",
        )
    g = Detail()
    for k, m in enumerate([pecan, velour, vellum, velour, honey, velour]):
        g.rounded(
            m,
            0,
            2.31,
            0.012 + k * 0.001,
            5.16 - 0.156 * k,
            4.357 - 0.156 * k,
            0.005,
            0.12,
            0.0007,
        )
    for i in range(-9, 10):
        for s in [-1, 1]:
            g.box(
                fabric, i * 0.221, 2.31 + s * 1.904, 0.019, 0.081, 0.081, 0.002, pi / 4
            )
    r.place("Braid and lozenge   /   recital rug", g, key="stage-rug")
