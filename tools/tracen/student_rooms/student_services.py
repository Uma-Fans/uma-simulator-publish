"""School shop, infirmary and patisserie. Dimensions are local to the west wing."""

from math import cos, pi, sin, tau

from craft import clear, gold, iron, sage, teak
from joinery import brass, chrome, ink
from student_rooms.finishes import cherry, copper, crust, enamel, panel, syrup, tile
from student_rooms.infirmary import infirmary
from student_rooms.shop import goods, store
from teaching.atelier import (
    Detail,
    birch,
    biscuit,
    bright,
    cabinet,
    fern,
    graphite,
    honey,
    lemon,
    mint,
    pearl,
    pecan,
    planter,
    spruce,
    terracotta,
    zinc,
)

__all__ = ["cake", "cooker", "infirmary", "pastry", "store", "upper"]


def cake():
    g = Detail()
    g.turn(
        biscuit,
        0,
        0,
        [
            (0, 0.156),
            (0.017, 0.171),
            (0.034, 0.141),
            (0.078, 0.046),
            (0.118, 0.042),
            (0.138, 0.202),
            (0.149, 0.246),
            (0.159, 0.246),
        ],
        48,
    )
    g.turn(gold, 0, 0, [(0.15, 0.249), (0.156, 0.249)], 48)
    for i, m in enumerate([crust, pearl, cherry, crust, pearl]):
        g.turn(m, 0, 0, [(0.16 + i * 0.035, 0.202), (0.195 + i * 0.035, 0.202)], 48)
    g.turn(syrup, 0, 0, [(0.332, 0.202), (0.346, 0.207), (0.351, 0.199)], 48)
    for i in range(24):
        t = tau * i / 24
        x, y = 0.172 * cos(t), 0.172 * sin(t)
        if i % 2:
            g.ell(cherry, x, y, 0.381, 0.031, 0.031, 0.042, 9)
            for j in range(3):
                g.ell(
                    fern,
                    x + 0.013 * cos(t + 2 * j),
                    y + 0.013 * sin(t + 2 * j),
                    0.419,
                    0.014,
                    0.009,
                    0.004,
                    6,
                )
        else:
            g.skin(
                pearl,
                [
                    [
                        (
                            x + r * cos(a) * (1 + 0.22 * cos(6 * a + z * 82)),
                            y + r * sin(a) * (1 + 0.22 * cos(6 * a + z * 82)),
                            0.35 + z,
                        )
                        for a in [tau * j / 18 for j in range(18)]
                    ]
                    for r, z in [
                        (0.023, 0),
                        (0.031, 0.021),
                        (0.012, 0.054),
                        (0.003, 0.063),
                    ]
                ],
            )
    return g


def cooker():
    g = Detail()
    g.rounded(enamel, 0, 0, 0.467, 2.249, 0.851, 0.934, 0.046, 0.017)
    g.rounded(graphite, 0, 0, 0.941, 2.261, 0.887, 0.044, 0.042, 0.007)
    g.face(pecan, 0, -0.43, 0.438, 2.147, 0.659, 0.053, 0.072)
    for x in [-0.531, 0.531]:
        g.face(brass, x, -0.458, 0.433, 1.019, 0.583, 0.034, 0.079)
        g.face(spruce, x, -0.477, 0.433, 0.959, 0.53, 0.027, 0.067)
        g.face(ink, x, -0.495, 0.399, 0.831, 0.333, 0.014, 0.059)
        g.handle(gold, x, -0.51, 0.623, 0.757)
        for y in [-0.179, 0.196]:
            g.turn(zinc, x, y, [(0.965, 0.168), (0.973, 0.169), (0.988, 0.145)])
            for j in range(3):
                g.box(iron, x, y, 0.992, 0.448, 0.024, 0.021, j * pi / 3)
    for j in range(8):
        x = (j - 3.5) * 0.248
        g.rod(gold, (x, -0.42, 0.833), (x, -0.512, 0.833), 0.053, 16, 0.048)
        g.box(iron, x, -0.514, 0.841, 0.009, 0.006, 0.034)
    for x, r in [(-0.53, 0.216), (0.454, 0.184)]:
        m = copper if x > 0 else zinc
        g.turn(
            m,
            x,
            -0.016,
            [
                (1.005, r * 0.887),
                (1.039, r),
                (1.254, r),
                (1.268, r + 0.014),
                (1.28, r - 0.017),
                (1.313, 0.096),
                (1.32, 0.04),
            ],
            28,
        )
        g.turn(teak, x, -0.016, [(1.32, 0.028), (1.351, 0.048), (1.369, 0.039)])
        for s in [-1, 1]:
            g.pipe(
                brass,
                [
                    (x + r * s, -0.094, 1.203),
                    (x + (r + 0.087) * s, -0.078, 1.216),
                    (x + (r + 0.087) * s, 0.052, 1.216),
                    (x + r * s, 0.059, 1.203),
                ],
                0.011,
            )
    g.box(gold, 0, -0.048, 2.593, 2.472, 1.031, 0.136)
    g.frustum(enamel, 0, 0.018, 2.647, 3.154, 2.468, 1.024, 1.322, 0.629)
    g.box(enamel, 0, 0.08, 3.589, 1.322, 0.633, 0.899)
    g.box(bright, 0, -0.271, 2.521, 1.747, 0.309, 0.027)
    return g


def upper():
    g = Detail()
    g.box(spruce, 0, 0, 1.22, 2.119, 0.511, 1.347)
    for s in [-1, 0, 1]:
        x = s * 0.687
        g.inside(enamel, x, -0.273, 1.221, 0.676, 1.271)
        g.face(gold, x, -0.297, 1.246, 0.569, 1.128, 0.018, 0.081)
        g.face(spruce, x, -0.315, 1.246, 0.553, 1.105, 0.021, 0.074)
        g.face(clear, x, -0.341, 1.248, 0.524, 1.071, 0.009, 0.072)
        g.ell(brass, x + 0.233, -0.371, 0.815, 0.024, 0.038, 0.026, 9)
    g.box(mint, 0, 0, 1.937, 2.204, 0.642, 0.105)
    g.rod(brass, (-1.006, -0.148, 0.488), (1.006, -0.148, 0.488), 0.015)
    for i in range(5):
        x = (i - 2) * 0.393
        m = copper if i % 2 else zinc
        g.rod(brass, (x, -0.16, 0.471), (x, -0.16, 0.113), 0.018)
        g.rod(m, (x, -0.144, 0.053), (x, -0.259, 0.053), 0.144 + i * 0.008, 22)
        g.rod(m, (x, -0.258, 0.053), (x, -0.27, 0.053), 0.117, 22)
    return g


def pastry(room):
    g = Detail()
    g.box(tile, 3.765, 0, 1.756, 0.069, 10.194, 2.357)
    # Fit the west lining against the partition and stop at the outer edges
    # of the two 109 mm timber jambs in the return wing.
    door_y = 147.27 - room.p[1]
    jamb_edge = 0.75 + 0.109 / 2
    for start, end in [(-5.1415, door_y - jamb_edge), (door_y + jamb_edge, 5.1415)]:
        g.slab(sage, -3.970, -3.901, start, end, 0.0075, 0.9885)
    g.box(sage, 3.789, 0, 0.498, 0.069, 10.283, 0.981)
    room.place("Glazed splashback", g)
    room.place("Pastry ovens   /   enamel and copper", cooker, 3.296, -1.693, a=-pi / 2)
    for i, y in enumerate([0.589, 2.807]):
        room.place(
            "Under-counter storage",
            lambda: cabinet(2.136, 0.793, 0.96, enamel, 3, False, biscuit),
            3.303,
            y,
            0.009,
            a=-pi / 2,
            key="green-base",
        )
        room.place(
            "Pan racks and china", upper, 3.459, y + 0.035, 1.82, -pi / 2, key="green-upper"
        )
    for i in range(2):
        room.place(
            "Marble pastry island",
            lambda: cabinet(2.82, 0.705, 0.974, enamel, 4, False, biscuit),
            (-1) ** i * 0.387,
            -0.823,
            a=pi / 2 if i == 0 else -pi / 2,
            key="pastry-base",
        )
        g = Detail()
        g.inside(enamel, 0, 0, 0, 1.531, 0.839)
        g.face(spruce, 0, -0.031, 0, 1.283, 0.647, 0.024, 0.094)
        g.face(mint, 0, -0.047, 0, 1.246, 0.618, 0.016, 0.089)
        g.arch(spruce, 0, -0.061, 0.007, 0.158, 0.186, 0.029, 0.019, 28, pi, tau)
        for s in [-1, 1]:
            g.box(spruce, 0.171 * s, -0.061, 0.089, 0.03, 0.024, 0.163)
            for j in range(4):
                g.ell(
                    spruce,
                    s * (0.213 + 0.072 * j),
                    -0.061,
                    -0.092 + 0.047 * j,
                    0.046,
                    0.012,
                    0.036,
                    7,
                )
        room.place(
            "Moulded island ends", g, 0, -0.823 - 1.427 * (-1) ** i, 0.504, i * pi
        )
        g = Detail()
        g.turn(
            copper,
            0,
            0,
            [
                (2.901, 0.416),
                (2.931, 0.42),
                (3.126, 0.191),
                (3.151, 0.062),
                (3.228, 0.042),
            ],
            36,
        )
        g.turn(bright, 0, 0, [(2.898, 0.391), (2.906, 0.395)])
        g.rod(brass, (0, 0, 3.205), (0, 0, 4.134), 0.013)
        room.place("Patisserie   /   brass bell shade", g, 0, -1.575 + i * 1.622)
    room.place("Chocolate and strawberries", cake, 0.037, -1.749, 0.976)
    g = Detail()
    g.turn(
        zinc,
        0,
        0,
        [
            (0, 0.125),
            (0.034, 0.174),
            (0.139, 0.214),
            (0.176, 0.244),
            (0.189, 0.245),
            (0.181, 0.231),
            (0.066, 0.18),
            (0.03, 0.082),
        ],
        36,
    )
    g.turn(syrup, 0, 0, [(0.086, 0.18), (0.116, 0.199)])
    for i in range(5):
        g.pipe(
            chrome,
            [
                (
                    0.032 * j + 0.049 * cos(i * 1.256) * sin(j * pi / 8),
                    0.058 * sin(i * 1.256) * sin(j * pi / 8),
                    0.084 + 0.021 * j,
                )
                for j in range(9)
            ],
            0.0021,
            6,
        )
    g.rod(birch, (0.253, 0, 0.252), (0.406, 0, 0.363), 0.018)
    for i in range(4):
        goods(g, -0.372, 0.548 - 0.165 * i, 0.002, i + 3, 3)
    g.rod(birch, (0.397, 0.316, 0.061), (0.483, 0.866, 0.061), 0.055, 22)
    g.rod(honey, (0.381, 0.22, 0.061), (0.5, 0.969, 0.061), 0.017)
    room.place("Mixing bowl, whisk and rolling pin", g, 0.023, -0.551, 0.981)
    g = Detail()
    for j in range(3):
        g.box(honey, 0, 0, 0.249 + j * 0.51, 3.697, 0.863, 0.101)
        for i in range(4):
            x = (i - 1.5) * 0.896
            z = 0.393 + 0.51 * j
            g.box(birch, x, 0, z, 0.849, 0.729, 0.196)
            g.box(terracotta, x, -0.36, z, 0.788, 0.026, 0.048)
            g.handle(pecan, x, -0.37, z)
            for k in range(5):
                for l in range(3):
                    m = (cherry, lemon, crust, fern)[(i + j) % 4]
                    g.ell(
                        m,
                        x + (k - 2) * 0.143,
                        (l - 1) * 0.214,
                        z + 0.133 + 0.016 * sin(i * k + j),
                        0.072,
                        0.094,
                        0.069,
                        7,
                    )
    for x in [-1.794, 1.794]:
        g.box(pecan, x, 0, 0.798, 0.077, 0.896, 1.592)
    g.face(enamel, 0, 0.138, 2.143, 3.78, 0.493, 0.074)
    g.sign(biscuit, "P Â T I S S E R I E", 0, 0.094, 2.143, 2.843, 0.214)
    room.place("Market   /   fresh produce", g, -0.254, 4.483)
    for i, y in enumerate([0.113, 1.552]):
        g = Detail()
        g.rounded(zinc, 0, 0, 1.36, 1.419, 0.934, 2.71, 0.057, 0.011)
        for j in range(2):
            g.face(panel, 0, -0.478, 0.713 + j * 1.34, 1.376, 1.307, 0.077, 0.023)
            g.rod(
                iron,
                (0.526, -0.555, 0.985 + j * 0.747),
                (0.526, -0.555, 1.281 + j * 0.747),
                0.019,
            )
        for j in range(6):
            g.box(iron, 0, -0.521, 2.44 + 0.027 * j, 1.118, 0.013, 0.013)
        room.place("Refrigerator", g, -3.181, y, 0.004, a=pi / 2)
    for i, y in enumerate([-4.039, -1.77]):
        room.place(
            "Preparation drawers",
            lambda: cabinet(2.18, 0.727, 0.921, mint, 4, True, biscuit),
            -3.182,
            y,
            0.009,
            a=pi / 2,
            key="prep",
        )
    room.place("Herbs by the door", planter, 3.021, -4.364, key="fern")
