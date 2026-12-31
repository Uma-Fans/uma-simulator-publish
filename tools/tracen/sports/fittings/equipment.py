"""Portable throwing and ball equipment shared between stores and courts."""

from math import cos, pi, sin

from mathutils import Vector
from sports.fittings.kit import (
    Unit,
    blue,
    card,
    coral,
    foam,
    ivory,
    linen,
    navy,
    pine,
    slate,
    tan,
    woods,
    yellow,
)


def throwing_kit(k, c):
    a = k.a

    def rack(g):
        for x in (-0.876, 0.876):
            for y in (-0.278, 0.278):
                g.box(pine, x, y, 1.174, 0.047, 0.047, 2.344)
                for i in range(13):
                    g.box(slate, x, y - 0.024, 0.143 + i * 0.169, 0.014, 0.002, 0.028)
        for z in (0.106, 0.621, 1.163, 1.706, 2.291):
            g.box(pine, 0, 0, z, 1.791, 0.601, 0.056)
            g.box(a.steel, 0, 0, z + 0.025, 1.737, 0.542, 0.013)
        for x in (-0.442, 0.442):
            g.box(navy, x, -0.303, 1.711, 0.449, 0.009, 0.048)
            g.box(ivory, x, -0.309, 1.711, 0.324, 0.005, 0.026)

    def carton(g):
        g.box(card, 0, 0, 0.156, 0.467, 0.374, 0.311)
        g.box(a.wood, 0, 0, 0.271, 0.482, 0.392, 0.034)
        g.box(card, 0, 0, 0.302, 0.479, 0.39, 0.041)
        g.box(linen, 0, -0.192, 0.199, 0.202, 0.012, 0.093)
        for j in range(3):
            g.box(navy, -0.019, -0.199, 0.178 + j * 0.021, 0.118 - 0.021 * j, 0.003, 0.007)
        g.box(tan, 0, 0, 0.323, 0.05, 0.392, 0.003)

    def bin_case(g, m):
        g.frustum(m, 0, 0, 0, 0.283, 0.496, 0.392, 0.553, 0.438)
        g.edge(navy, 0, 0, 0.288, 0.567, 0.456, 0.056)
        g.box(ivory, 0, -0.221, 0.148, 0.266, 0.019, 0.111)
        g.box(slate, 0, -0.232, 0.229, 0.164, 0.011, 0.036)
        for s in (-1, 1):
            g.box(m, s * 0.248, -0.203, 0.139, 0.031, 0.041, 0.237)
            g.box(foam, s * 0.241, 0, 0.318, 0.044, 0.391, 0.01)

    def gym_mat(g):
        g.edge(navy, 0, 0, 0.082, 1.956, 1.251, 0.164, 0.052)
        g.edge(blue, 0, 0, 0.101, 1.95, 1.247, 0.14, 0.041)
        g.edge(foam, 0, 0, 0.149, 1.954, 1.248, 0.006, 0.031)
        for side in (-1, 1):
            for x in (-0.528, 0.528):
                g.tube(
                    slate,
                    [
                        (x - 0.113, 0.621 * side, 0.084),
                        (x - 0.088, 0.655 * side, 0.045),
                        (x + 0.087, 0.655 * side, 0.045),
                        (x + 0.114, 0.621 * side, 0.084),
                    ],
                    0.011,
                )
        g.box(linen, 0, -0.627, 0.087, 0.231, 0.009, 0.083)

    def cage(g):
        for i in range(14):
            x = -0.651 + i * 0.1
            for y in (-0.412, 0.412):
                g.rod(woods, (x, y, 0.157), (x, y, 0.92), 0.009)
        for y in (-0.412, 0.412):
            for z in (0.142, 0.213, 0.893):
                g.rod(tan, (-0.666, y, z), (0.666, y, z), 0.022)
        for x in (-0.653, 0.653):
            for z in (0.142, 0.213, 0.893):
                g.rod(tan, (x, -0.422, z), (x, 0.422, z), 0.021)
            for i in range(9):
                y = (i - 4) * 0.102
                g.rod(woods, (x, y, 0.147), (x, y, 0.909), 0.009)
            for y in (-0.338, 0.338):
                g.rod(slate, (x - 0.021, y, 0.057), (x + 0.021, y, 0.057), 0.057, 12)
                g.box(a.silver, x, y, 0.111, 0.031, 0.081, 0.056)
        g.box(a.steel, 0, 0, 0.169, 1.301, 0.789, 0.043)

    for i in range(4):
        x = 23.513 - 1.824 * i
        k.place(c, "rack", "Steel storage • adjustable shelving", (x, 208.82, 0.053), 0, rack)
        for j in range(3):
            for row in (0, 1, 4) if j != 1 else (0, 4):
                z = [0.137, 0.652, 1.194, 1.737, 2.322][row]
                k.place(
                    c,
                    "carton",
                    "Quartermaster • inventory boxes",
                    (x + (j - 1) * 0.533, 208.824, z + 0.053),
                    0,
                    carton,
                )
        for j in range(6):
            k.place(
                c,
                ("ball", j % 2),
                "Quartermaster • practice balls",
                (x + (j - 2.5) * 0.263, 208.77, 1.249),
                0,
                lambda g, j=j: k.ball(g, j % 2),
            )
        for j in range(3):
            k.place(
                c,
                ("bin", j),
                "Quartermaster • colour tubs",
                (x + (j - 1) * 0.571, 208.794, 1.791),
                0,
                lambda g, j=j: bin_case(g, [navy, pine, blue][j]),
            )
    for i in range(3):
        y = 201.774 + 1.863 * i
        k.place(c, "rack", "Steel storage • wall shelf", (25.513, y, 0.053), -pi / 2)
        for j in range(3):
            for row in (0.19, 1.247, 2.375):
                k.place(c, "carton", "Quartermaster • reserve stock", (25.452, y + 0.523 * (j - 1), row), -pi / 2)
            for row in (0.705, 1.79):
                k.place(c, ("bin", j), "Quartermaster • towel bins", (25.447, y + 0.571 * (j - 1), row), -pi / 2)
    for i in range(3):
        k.place(
            c,
            "landing",
            "High jump • layered landing pad",
            (19.877 + 0.054 * i, 203.858, 0.057 + i * 0.172),
            0.023 - 0.041 * i,
            gym_mat,
        )
        k.place(c, ("bin", i), "Quartermaster • stackable tubs", (15.355, 204.886, 0.055 + i * 0.324), pi + 0.149)
        k.label(c, ["05", "10", "15"][i], (15.321, 205.117, 0.203 + i * 0.324), 0.104, pi + 0.149, navy)
    for i, (x, y) in enumerate(
        [
            (15.987, 204.321),
            (16.768, 204.394),
            (16.453, 204.114),
            (16.468, 204.688),
            (16.018, 203.853),
            (16.024, 204.875),
        ]
    ):
        k.place(
            c,
            ("cone", i),
            "Practice • nested cones",
            (x, y, 0.056),
            i * 0.345,
            lambda g, i=i: k.cone(g, [coral, blue, yellow, navy, pine, coral][i], 3 + i),
        )
    k.place(c, "cage", "Practice • rolling ball cage", (22.545, 203.815, 0.053), 0.139, cage)
    k.place(a.court, "cage", "Practice • rolling ball cage", (118.797, 37.085, 0.054), 0)
    for base, angle, coll in [((22.545, 203.815), 0.139, c), ((118.797, 37.085), 0, a.court)]:
        for layer in range(3):
            for i in range(5):
                for j in (-1, 0, 1):
                    u, v = (i - 2) * 0.244, 0.242 * j
                    kind = (i + j + layer) % 2 if coll == c else 0
                    k.place(
                        coll,
                        ("ball", kind),
                        "Cage • inflated balls",
                        (
                            base[0] + u * cos(angle) - v * sin(angle),
                            base[1] + v * cos(angle) + u * sin(angle),
                            0.245 + layer * 0.241,
                        ),
                        k.rng.random() * pi,
                    )
    for j, p in enumerate(
        [(21.206, 204.801, 0.055), (20.782, 204.801, 0.055), (20.994, 205.086, 0.055), (20.994, 204.893, 0.295)]
    ):
        kind = 4 if j in (0, 3) else 3
        k.place(c, ("ball", kind), "Practice • weighted leather balls", p, 0, lambda g, kind=kind: k.ball(g, kind))
    g = Unit()
    for j in range(7):
        x = 14.459 + 0.261 * j
        for s in (-1, 1):
            g.rod(a.silver, (x, 202.65 + s * 0.495, 0.098), (x, 202.65 + s * 0.495, 0.951), 0.017)
            g.box(a.lead, x, 202.65 + s * 0.495, 0.08, 0.244, 0.043, 0.05)
        g.box(foam, x, 202.65, 0.983, 0.069, 1.034, 0.083)
        for s in (-1, 1):
            g.box(navy, x, 202.65 + s * 0.291, 0.983, 0.071, 0.121, 0.085)
    # Wall-mounted timber brackets keep the loops from sliding across
    # the windows. Metal retainers are aligned with the inclined shafts.
    g.box(woods, 16.993, 200.864, 0.877, 1.413, 0.131, 0.123)
    g.box(woods, 21.497, 200.919, 0.877, 1.27, 0.207, 0.123)
    for j in range(6):
        x = 16.276 + j * 0.193
        g.turn(a.lead, x, 201.098, [(0.055, 0.052), (0.082, 0.051)], 10)
        u = x + 0.168
        g.tube(
            a.silver,
            [
                (u - 0.051, 200.92, 0.877),
                (u - 0.045, 201.063, 0.877),
                (u, 201.097, 0.877),
                (u + 0.045, 201.063, 0.877),
                (u + 0.051, 200.92, 0.877),
            ],
            0.009,
        )

        g.rod(slate, (x, 201.098, 0.052), (x + 0.386, 200.967, 1.947), 0.036)
        for t in (0, 0.48):
            g.rod(
                yellow,
                (x + 0.092 + t * 0.193, 201.063, 0.505 + t),
                (x + 0.149 + t * 0.193, 201.045, 0.783 + t),
                0.037,
            )
        start = len(g.v)
        g.coil(navy, 0, 0, 0, 0.105, 0.014, 16)
        g.pose(start, (x + 0.408, 200.97, 2.035), (pi / 2, 0.18, 0))
    for i in range(3):
        for j in range(7 + i):
            g.edge(a.lead, 17.387 + 0.523 * i, 203.37, 0.082 + 0.054 * j, 0.47, 0.492, 0.054, 0.039)
            g.box(a.steel, 17.387 + 0.523 * i, 203.611, 0.103 + 0.054 * j, 0.375, 0.011, 0.008)
    for j in range(2):
        x = 21.507 + j * 0.391
        u = x + (0.877 - 0.079) * (j * 0.404 - 0.746) / 2.21
        g.turn(a.lead, x, 201.031, [(0.055, 0.098), (0.103, 0.091)], 12)
        g.tube(
            a.silver,
            [
                (u - 0.099, 201.014, 0.877),
                (u - 0.099, 201.16, 0.877),
                (u, 201.246, 0.877),
                (u + 0.099, 201.16, 0.877),
                (u + 0.099, 201.014, 0.877),
            ],
            0.014,
        )

        g.rod(ivory, (x, 201.031, 0.079), (x + j * 0.404 - 0.746, 201.293, 2.289), 0.084, 14)
        for i in range(4):
            t = i * 0.197 + 0.08
            v = Vector((j * 0.404 - 0.746, 0.262, 2.21))
            o = Vector((x, 201.031, 0.079))
            g.rod(coral, o + v * t, o + v * (t + 0.107), 0.085, 16)
        g.rod(coral, (x + j * 0.404 - 0.746, 201.332, 2.289), (x + j * 0.404 - 0.746, 201.389, 2.289), 0.29, 28)
        g.rod(ivory, (x + j * 0.404 - 0.746, 201.389, 2.289), (x + j * 0.404 - 0.746, 201.407, 2.289), 0.268, 28)
        k.label(c, str(2 + 2 * j), (x + j * 0.404 - 0.746, 201.414, 2.289), 0.421, pi, coral)
    g.finish("Quartermaster • hurdles, track markers and riser blocks", c)
