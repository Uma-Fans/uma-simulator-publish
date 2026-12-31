"""Display stock, cabinets, refrigerator and checkout."""

from math import pi
from random import Random

from craft import clear, iron, ivory
from joinery import brass, chrome, ink, paper
from student_rooms.finishes import panel
from teaching.atelier import (
    Detail,
    birch,
    biscuit,
    bright,
    cabinet,
    canvas,
    fern,
    graphite,
    honey,
    lemon,
    mint,
    navy,
    palette,
    pearl,
    pecan,
    porcelain,
    rose,
    stool,
    terracotta,
    zinc,
)


def goods(g, x, y, z, k, kind=0):
    colour = palette[k % len(palette)]
    lid = palette[(k + 4) % len(palette)]
    if kind == 0:
        g.turn(
            colour,
            x,
            y,
            [
                (z, 0.032),
                (z + 0.012, 0.041),
                (z + 0.155, 0.041),
                (z + 0.19, 0.022),
                (z + 0.216, 0.018),
            ],
            10,
        )
        g.turn(paper, x, y, [(z + 0.052, 0.042), (z + 0.118, 0.042)], 10)
        g.turn(lid, x, y, [(z + 0.198, 0.024), (z + 0.231, 0.024)], 10)
        g.box(colour, x, y - 0.042, z + 0.084, 0.038, 0.003, 0.029)
    elif kind == 1:
        h = 0.143 + 0.009 * (k % 5)
        g.box(colour, x, y, z + h / 2, 0.112, 0.128, h)
        g.box(paper, x, y - 0.065, z + h * 0.57, 0.084, 0.004, 0.047)
        g.box(ink, x, y - 0.068, z + h * 0.611, 0.061, 0.002, 0.009)
        g.box(lid, x, y - 0.068, z + 0.024, 0.099, 0.002, 0.019)
        g.box(lid, x, y, z + h, 0.119, 0.135, 0.019)
    elif kind == 2:
        g.frustum(colour, x, y, z, z + 0.149, 0.1, 0.088, 0.112, 0.008)
        for dz in [0.014, 0.147]:
            g.box(lid, x, y, z + dz, 0.109, 0.011, 0.008)
        g.ell(paper, x, y - 0.027, z + 0.08, 0.042, 0.01, 0.031, 6)
        g.box(rose, x, y - 0.037, z + 0.08, 0.031, 0.004, 0.008)
    else:
        g.turn(colour, x, y, [(z, 0.049), (z + 0.012, 0.057), (z + 0.116, 0.057)], 10)
        g.turn(lid, x, y, [(z + 0.115, 0.061), (z + 0.136, 0.061)], 10)
        g.box(paper, x, y - 0.058, z + 0.065, 0.074, 0.004, 0.046)


def chiller(n):
    g = Detail()
    g.rounded(panel, 0, 0, 1.211, 1.39, 0.817, 2.422, 0.047, 0.01)
    g.box(graphite, 0, -0.348, 1.188, 1.327, 0.208, 1.96)
    g.box(porcelain, 0, -0.529, 1.204, 1.229, 0.25, 1.838)
    g.box(graphite, 0, -0.413, 0.131, 1.289, 0.057, 0.19)
    for j in range(9):
        g.box(zinc, 0, -0.455, 0.052 + j * 0.019, 1.27, 0.026, 0.009)
    for j in range(6):
        z = 0.319 + j * 0.293
        g.box(zinc, 0, -0.756, z - 0.017, 1.225, 0.263, 0.034)
        g.box(bright, 0, -0.855, z - 0.008, 1.214, 0.018, 0.009)
        for i in range(11):
            goods(g, (i - 5) * 0.107, -0.758, z, (j * 3 + n + i // 4) % 12)
    for s in [-1, 1]:
        g.box(panel, s * 0.654, -0.669, 1.155, 0.077, 0.557, 2.292)
        g.box(clear, s * 0.313, -0.91, 1.214, 0.594, 0.012, 1.85)
        g.box(iron, s * 0.012, -0.916, 1.2, 0.018, 0.041, 1.922)
        g.rod(chrome, (s * 0.06, -0.955, 0.89), (s * 0.06, -0.955, 1.384), 0.014)
        for z in [0.91, 1.36]:
            g.rod(chrome, (s * 0.06, -0.91, z), (s * 0.06, -0.955, z), 0.012)
    g.box(navy, 0, -0.677, 2.264, 1.375, 0.544, 0.253)
    g.box(bright, 0, -0.955, 2.265, 1.303, 0.014, 0.181)
    g.sign(
        ink,
        ["冷たい飲み物", "MILK   &   TEA", "果汁飲料"][n],
        0,
        -0.967,
        2.266,
        0.85,
        0.112,
    )
    return g


def shelf(n):
    g = Detail()
    r = Random(287 + n)
    h = 1.514 if n < 4 else 2.098
    g.box(pecan, 0, 0.152, h * 0.5, 1.693, 0.054, h)
    for s in [-1, 1]:
        g.box(honey, 0.833 * s, -0.013, h * 0.5, 0.052, 0.39, h)
    g.box(honey, 0, 0, 0.089, 1.704, 0.38, 0.178)
    for j in range(4 if n < 4 else 6):
        z = 0.203 + j * 0.302
        g.box(birch, 0, -0.037, z - 0.022, 1.676, 0.392, 0.044)
        g.box(honey, 0, -0.241, z - 0.018, 1.719, 0.029, 0.053)
        kind = (n + j) % 3 + 1
        for i in range(12):
            k = (i // 3 + 3 * j + 2 * n) % 12
            if r.random() < 0.057:
                continue
            goods(g, (i - 5.5) * 0.131, -0.115 + r.uniform(-0.03, 0.024), z, k, kind)
        for i in range(4):
            x = (i - 1.5) * 0.399
            g.box(paper, x, -0.26, z - 0.021, 0.184, 0.012, 0.054)
            g.box(rose, x - 0.04, -0.267, z - 0.02, 0.068, 0.003, 0.016)
            g.box(ink, x + 0.038, -0.267, z - 0.019, 0.057, 0.003, 0.012)
    g.box(pecan, 0, -0.022, h - 0.067, 1.74, 0.467, 0.159)
    g.sign(
        ivory,
        [
            "文 房 具",
            "ノート",
            "お 菓 子",
            "S N A C K S",
            "焼き菓子",
            "T R A C E N",
            "BOOKS",
            "学 園 用 品",
        ][n],
        0,
        -0.258,
        h - 0.065,
        0.758,
        0.086,
    )
    return g


def till():
    g = Detail()
    g.rounded(pecan, 0, 0, 0.953, 2.63, 0.86, 0.091, 0.051, 0.016)
    g.rounded(ink, 0, 0, 0.093, 2.543, 0.816, 0.142, 0.051, 0.005)
    g.rounded(biscuit, 0, 0, 0.524, 2.49, 0.798, 0.784, 0.047, 0.01)
    for z in [0.21, 0.821, 0.864]:
        g.box(brass, 0, -0.4, z, 2.425, 0.015, 0.017)
    g.sign(pecan, "T R A C E N    S T O R E", 0, -0.406, 0.529, 1.644, 0.143)
    g.rounded(porcelain, 0.302, 0, 1.055, 0.46, 0.417, 0.112, 0.027, 0.01)
    g.box(graphite, 0.302, -0.214, 1.048, 0.417, 0.009, 0.011)
    g.box(zinc, 0.302, 0, 1.245, 0.102, 0.091, 0.306)
    g.face(graphite, 0.302, 0, 1.425, 0.541, 0.325, 0.061)
    g.face(canvas, 0.302, -0.032, 1.425, 0.495, 0.269, 0.008)
    g.sign(pearl, "¥  460", 0.37, -0.037, 1.445, 0.23, 0.069)
    g.rounded(zinc, 0.938, 0.004, 1.082, 0.219, 0.217, 0.162, 0.042, 0.01)
    g.box(ink, 0.938, -0.021, 1.164, 0.162, 0.037, 0.009)
    g.box(paper, 0.938, -0.021, 1.194, 0.114, 0.003, 0.063)
    g.rounded(mint, -0.19, -0.242, 1.013, 0.291, 0.185, 0.025, 0.041, 0.006)
    for j in range(3):
        g.turn(brass, -0.24 + j * 0.045, -0.226, [(1.026, 0.014), (1.03, 0.014)], 12)
    g.box(honey, -0.749, 0.07, 1.092, 0.64, 0.332, 0.183)
    for j in range(4):
        for i in range(6):
            g.box(
                palette[(i + j) % 8],
                -0.749 + (i - 2.5) * 0.091,
                j * 0.075 - 0.081,
                1.21 + j * 0.012,
                0.081,
                0.036,
                0.17,
            )
    return g


def store(room):
    for i in range(3):
        room.place(
            "Drinks   /   backlit refrigerated case",
            lambda i=i: chiller(i),
            -2.761 + i * 1.412,
            4.593,
            key=("cold", i),
        )
    room.place("Wall supply shelves", lambda: shelf(4), 2.64, 4.893, key=("stock", 4))
    for i in range(3):
        room.place(
            "Supply shelves",
            lambda i=i: shelf(i + 5),
            3.559,
            3.533 - i * 1.827,
            a=-pi / 2,
            key=("stock", i + 5),
        )
    for i in range(2):
        g = Detail()
        g.box(honey, 0, 0.019, 0.77, 0.81, 0.109, 1.537)
        g.face((mint, navy)[i], 0, -0.039, 1.292, 0.732, 0.416, 0.031)
        g.sign(
            biscuit, ("今週のおすすめ", "学園限定")[i], 0, -0.06, 1.357, 0.589, 0.076
        )
        g.sign(
            paper,
            ("FRESH    PICKS", "SCHOOL    GOODS")[i],
            0,
            -0.06,
            1.224,
            0.484,
            0.056,
        )
        for j in range(3):
            z = 0.158 + j * 0.293
            g.box(birch, 0, -0.21, z, 0.844, 0.414, 0.041)
            for u in range(5):
                goods(
                    g,
                    (u - 2) * 0.153,
                    -0.27,
                    z + 0.021,
                    j * 3 + u // 3 + i,
                    (i + j) % 3,
                )
            g.box(pecan, 0, -0.417, z + 0.022, 0.841, 0.031, 0.066)
            g.box(paper, 0, -0.438, z + 0.024, 0.517, 0.009, 0.05)
            g.sign(
                ink,
                ("TEA   120", "BOX   230", "SNACK   160")[j],
                0,
                -0.445,
                z + 0.022,
                0.256,
                0.031,
            )
        room.place("Store   /   selection of the week", g, -0.323 + i * 2.472, -2.415)
    for row in range(2):
        for col in range(2):
            for side in [-1, 1]:
                n = row * 2 + col
                room.place(
                    "Store   /   gondola",
                    lambda n=n: shelf(n),
                    -0.323 + col * 2.472 + side * 0.219,
                    -1.457 + row * 1.752,
                    a=side * pi / 2,
                    key=("stock", n),
                )
    room.place("Counter   /   register and change", till, -2.713, -1.857, a=pi / 2)
    g = Detail()
    g.box(porcelain, 0, 0, 1.142, 1.71, 0.6, 2.284)
    g.box(ink, 0, -0.356, 1.115, 1.618, 0.424, 1.952)
    for s in [-1, 1]:
        g.box(chrome, s * 0.826, -0.479, 1.124, 0.073, 0.515, 2.248)
    for j in range(5):
        z = 0.258 + j * 0.35
        g.box(porcelain, 0, -0.546, z, 1.617, 0.398, 0.045)
        for i in range(4):
            x = (i - 1.5) * 0.392
            g.rounded(iron, x, -0.563, z + 0.055, 0.352, 0.278, 0.059, 0.029, 0.004, 2)
            g.ell(pearl, x - 0.083, -0.585, z + 0.104, 0.069, 0.08, 0.032, 7)
            for k in range(3):
                g.ell(
                    (terracotta, lemon, fern)[k],
                    x + 0.081,
                    -0.641 + k * 0.078,
                    z + 0.103,
                    0.052,
                    0.036,
                    0.036,
                    6,
                )
            g.rounded(clear, x, -0.563, z + 0.118, 0.358, 0.279, 0.079, 0.022, 0.006, 2)
            g.box(rose, x, -0.709, z + 0.091, 0.108, 0.026, 0.046)
    g.face(rose, 0, -0.498, 2.171, 1.725, 0.308, 0.474)
    g.sign(bright, "お弁当コーナー", 0, -0.738, 2.179, 1.331, 0.171)
    room.place("Lunch   /   bento case", g, -3.545, 0.419, a=pi / 2)
    room.place("Cashier   /   stool", stool, -3.383, -1.866, key="seat")
    room.place(
        "Stationery stand", lambda: case_of_cards(), 1.455, 2.731, a=0.151, key="gifts"
    )
    room.place(
        "Store   /   supplies",
        lambda: cabinet(1.669),
        -2.473,
        -4.801,
        a=pi,
        key="base169",
    )


def case_of_cards():
    g = Detail()
    g.box(honey, 0, 0, 0.061, 0.727, 0.678, 0.122)
    g.turn(brass, 0, 0, [(0.113, 0.052), (1.798, 0.052)])
    for i in range(4):
        k = len(g.v)
        g.box(pecan, 0, -0.241, 0.969, 0.578, 0.046, 1.453)
        for j in range(5):
            z = 0.269 + j * 0.278
            for u in range(2):
                x = (u - 0.5) * 0.26
                g.box(
                    palette[(j * 2 + u + i) % 12],
                    x,
                    -0.284,
                    z + 0.106,
                    0.232,
                    0.048,
                    0.204,
                )
                g.box(paper, x, -0.311, z + 0.119, 0.154, 0.008, 0.089)
                g.box(
                    palette[(j + 2 * u + 4) % 12],
                    x,
                    -0.317,
                    z + 0.134,
                    0.133,
                    0.005,
                    0.037,
                )
            g.box(zinc, 0, -0.298, z, 0.551, 0.121, 0.011)
            g.rod(
                chrome,
                (-0.275, -0.336, z + 0.064),
                (0.275, -0.336, z + 0.064),
                0.004,
                5,
            )
        g.spin(k, 0, 0, 0, i * pi / 2)
    g.turn(brass, 0, 0, [(1.714, 0.088), (1.766, 0.036)])
    return g
