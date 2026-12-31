"""Ward furniture, curtains and treatment area."""

from math import cos, pi, sin

from craft import clear, iron, oak, sage, trim
from joinery import chrome, ink, paper
from student_rooms.finishes import curtain, panel, yellow
from student_rooms.shop import goods
from teaching.atelier import (
    Detail,
    birch,
    biscuit,
    cabinet,
    canvas,
    fern,
    honey,
    mint,
    navy,
    palette,
    pearl,
    pecan,
    planter,
    porcelain,
    rose,
    stool,
    zinc,
)


def bed(n):
    g = Detail()
    for s in [-1, 1]:
        y = s * 1.084
        h = 0.967 if s < 0 else 1.211
        for t in [-1, 1]:
            x = t * 0.484
            g.rod(zinc, (x, y, 0.093), (x, y, h - 0.079), 0.029)
            g.rod(iron, (x - 0.027, y, 0.069), (x + 0.027, y, 0.069), 0.065, 14)
            g.rod(chrome, (x - 0.031, y, 0.069), (x + 0.031, y, 0.069), 0.031, 12)
            g.box(zinc, x, y, 0.138, 0.072, 0.053, 0.064)
            g.rod(porcelain, (x, -1.082, 0.448), (x, 1.082, 0.448), 0.031)
        g.pipe(
            porcelain,
            [
                (-0.485, y, 0.489),
                (-0.485, y, h - 0.094),
                (-0.475, y, h - 0.036),
                (-0.437, y, h),
                (0.43, y, h),
                (0.476, y, h - 0.036),
                (0.486, y, h - 0.094),
                (0.486, y, 0.489),
            ],
            0.029,
            10,
        )
        for z in [0.474, 0.716]:
            g.rod(panel, (-0.486, y, z), (0.486, y, z), 0.023)
        for x in [-0.209, 0, 0.209]:
            g.rod(porcelain, (x, y, 0.719), (x, y, h), 0.012)
    g.rounded(iron, 0, 0, 0.442, 0.988, 2.119, 0.088, 0.049, 0.012)
    g.rounded(pearl, 0, 0, 0.566, 1.023, 2.117, 0.194, 0.068, 0.036)
    g.rounded(yellow, 0, -0.366, 0.687, 1.046, 1.386, 0.12, 0.064, 0.053)
    g.rounded(pearl, 0, 0.631, 0.753, 0.877, 0.454, 0.195, 0.13, 0.081, 7)
    g.rounded(biscuit, 0, 0.543, 0.674, 1.008, 0.449, 0.03, 0.014, 0.007)
    g.rounded(biscuit, 0, 0.266, 0.743, 1.059, 0.227, 0.06, 0.042, 0.025)
    # Hand-drawn scallops and shallow undulations along the draped lower edge.
    for side in [-1, 1]:
        vs = []
        for j in range(39):
            y = -1.034 + 1.325 * j / 38
            for k in range(10):
                t = k / 9
                a = t * pi * 0.5
                vs.append(
                    (
                        side * (0.489 + 0.045 * sin(a) + 0.017 * t * sin(19 * y + n)),
                        y,
                        0.742 - 0.211 * t * t + 0.014 * t * cos(y * 13),
                    )
                )
        g.add(
            yellow,
            vs,
            [
                (q, q + 1, q + 11, q + 10)
                for j in range(38)
                for k in range(9)
                for q in [10 * j + k]
            ],
            True,
        )
        g.pipe(biscuit, vs[8::10], 0.0035, 6)
    return g


def privacy():
    g = Detail()
    for x in [-1.2, -0.374, 0.44, 1.213]:
        g.rod(chrome, (x, 0, 3.134), (x, 0, 4.134), 0.013)
    g.rod(chrome, (-1.313, 0, 3.152), (1.352, 0, 3.152), 0.026)
    vs = []
    for j in range(85):
        u = j / 84
        for k in range(7):
            t = k / 6
            vs.append(
                (
                    0.25 + u * 0.964 + 0.034 * sin(6 * u + 2 * t),
                    (0.032 + 0.043 * t) * sin(22 * pi * u + 0.41 * t),
                    3.053 - 2.921 * t + 0.019 * t * cos(21 * pi * u),
                )
            )
    g.add(
        curtain,
        vs,
        [
            (q, q + 1, q + 8, q + 7)
            for j in range(84)
            for k in range(6)
            for q in [7 * j + k]
        ],
        True,
    )
    for j in range(12):
        x = 0.25 + j * 0.088
        g.pipe(
            porcelain,
            [
                (x, 0.034 * cos(t), 3.108 + 0.071 * sin(t))
                for t in [i * pi / 9 for i in range(19)]
            ],
            0.006,
            6,
        )
    return g


def nurse_cart():
    g = Detail()
    for x in [-0.363, 0.363]:
        for y in [-0.22, 0.22]:
            g.rod(chrome, (x, y, 0.071), (x, y, 1.056), 0.017)
            g.rod(iron, (x - 0.017, y, 0.05), (x + 0.017, y, 0.05), 0.048, 12)
            g.rod(zinc, (x - 0.021, y, 0.05), (x + 0.021, y, 0.05), 0.024)
        g.pipe(
            chrome,
            [
                (x, -0.218, 0.987),
                (x, -0.218, 1.084),
                (x, -0.183, 1.128),
                (x, 0.183, 1.128),
                (x, 0.218, 1.084),
                (x, 0.218, 0.987),
            ],
            0.017,
        )
    for z in [0.18, 0.521, 0.93]:
        g.rounded(panel, 0, 0, z, 0.752, 0.476, 0.04, 0.036, 0.008)
        for s in [-1, 1]:
            g.box(zinc, 0, s * 0.232, z + 0.032, 0.711, 0.022, 0.06)
    for j in range(4):
        g.rounded(
            (pearl, sage)[j % 2],
            0,
            0,
            0.235 + j * 0.07,
            0.602,
            0.353,
            0.07,
            0.056,
            0.025,
        )
    for j in range(3):
        goods(g, (j - 1) * 0.163, 0.045, 0.542, j + 5, 1)
    for j in range(5):
        goods(g, 0.274 - j * 0.131, 0.086, 0.951, j + 2, 3)
    g.rounded(trim, 0.014, -0.08, 0.966, 0.394, 0.154, 0.036, 0.042, 0.012)
    return g


def infirmary(room):
    for i in range(3):
        x = -2.22 + i * 2.158
        room.place(
            "Ward   /   linen and enamel", lambda i=i: bed(i), x, 3.783, a=-0.019 * i
        )
        room.place(
            "Ward   /   retractable screen",
            privacy,
            x + 0.886,
            3.51,
            a=pi / 2,
            key="screen",
        )
        room.place(
            "Ward   /   bedside locker",
            lambda: cabinet(0.504, 0.52, 0.706, porcelain, 1, True, porcelain),
            x - 0.867,
            4.502,
            0.009,
            key="bedside",
        )
    room.place("Ward   /   cart", nurse_cart, -0.873, 1.66, a=-0.43)
    room.place(
        "Ward   /   treatment cabinet",
        lambda: cabinet(2.207, 0.552, 0.951, birch, 4, True, porcelain),
        -3.391,
        -0.776,
        0.009,
        a=pi / 2,
    )
    room.place(
        "Nurse station",
        lambda: cabinet(1.729, 0.718, 0.91, honey, 3, False, porcelain),
        1.912,
        -0.594,
        0.009,
        a=0.095,
    )
    room.place("Ward stool", stool, 1.797, 0.353, 0.009, key="seat")
    room.place("Ward stool", stool, -2.524, -1.16, 0.009, key="seat")
    for n in [-1, 1]:
        g = Detail()
        g.rounded(panel, 0, 0, 1.199, 1.277, 0.597, 2.368, 0.024, 0.006)
        g.box(navy, 0, -0.291, 1.531, 1.175, 0.081, 1.556)
        for j in range(5):
            z = 0.806 + j * 0.29
            g.box(porcelain, 0, -0.402, z, 1.172, 0.231, 0.034)
            for i in range(6):
                goods(g, (i - 2.5) * 0.179, -0.445, z + 0.019, i + j, 1 if i % 2 else 3)
        for s in [-1, 1]:
            g.box(clear, 0.29 * s, -0.56, 1.552, 0.57, 0.013, 1.554)
            g.box(zinc, 0.018 * s, -0.569, 1.552, 0.021, 0.029, 1.563)
            g.inside(panel, 0.294 * s, -0.307, 0.409, 0.572, 0.598)
            g.handle(chrome, 0.296 * s, -0.339, 0.558)
            g.rod(chrome, (0.057 * s, -0.604, 1.307), (0.057 * s, -0.604, 1.529), 0.013)
            g.box(panel, s * 0.603, -0.402, 1.539, 0.052, 0.333, 1.613)
        g.box(porcelain, 0, -0.393, 2.356, 1.276, 0.337, 0.059)
        room.place(
            "Ward   /   glass linen cupboard",
            g,
            3.067 if n > 0 else -3.388,
            -2.952 if n > 0 else 1.096,
            a=-pi / 2 * n,
        )
    g = Detail()
    g.box(honey, 0, 0, 0, 1.914, 0.052, 1.191)
    g.box(sage, 0, -0.029, 0, 1.815, 0.016, 1.09)
    for i in range(3):
        x = (i - 1) * 0.477
        g.box(paper, x, -0.047, 0.041 - i * 0.039, 0.343, 0.014, 0.571)
        g.box(rose, x, -0.057, 0.212 - i * 0.039, 0.285, 0.01, 0.057)
        for j in range(8):
            g.box(
                ink,
                x,
                -0.057,
                0.121 - i * 0.039 - j * 0.034,
                0.231 - 0.017 * (j % 3),
                0.004,
                0.005,
            )
    g.sign(ink, "保 健 室", 0, -0.06, 0.437, 0.711, 0.103)
    room.place("Health notices", g, -3.741, -0.83, 1.974, pi / 2)
    g = Detail()
    for i in range(5):
        g.box(palette[i], -0.391 + i * 0.071, 0.11, 0.174, 0.068, 0.214, 0.348)
        g.box(paper, -0.391 + i * 0.071, -0.001, 0.212, 0.049, 0.007, 0.162)
    for i in range(3):
        goods(g, 0.147 + i * 0.184, 0.115, 0.001, 2 + i, 3)
    g.box(ink, 0, -0.169, 0.019, 0.306, 0.278, 0.038, 0.11)
    g.box(paper, 0, -0.17, 0.042, 0.292, 0.261, 0.012, 0.11)
    room.place("Ward   /   records and supplies", g, 1.912, -0.594, 0.9191, 0.095)
    room.place("Ward   /   schefflera", planter, -2.761, -3.972, key="fern")
    g = Detail()
    for m, h, d in [
        (sage, 0.487, 0.917),
        (oak, 0.959, 0.061),
        (pecan, 0.079, 0.153),
        (pecan, 3.679, 0.072),
    ]:
        g.box(m, 0, 0.003, h, 7.825, 0.104, d)
    for i in range(3):
        x = -2.22 + i * 2.158
        g.face(panel, x, -0.054, 1.486, 1.446, 0.183, 0.067)
        g.face(biscuit, x - 0.517, -0.096, 1.49, 0.347, 0.119, 0.012)
        g.sign(ink, "0" + str(i + 1), x - 0.52, -0.105, 1.49, 0.159, 0.073)
        for j in range(3):
            g.rod(
                zinc,
                (x + 0.188 * j, -0.084, 1.483),
                (x + 0.188 * j, -0.115, 1.483),
                0.034,
            )
    g.face(fern, -1.762, -0.065, 2.589, 2.511, 1.271, 0.044)
    g.face(mint, -1.762, -0.095, 2.589, 2.425, 1.187, 0.026)
    for i in range(4):
        x = -2.519 + 0.501 * i
        g.box(paper, x, -0.122, 2.612 - 0.028 * i, 0.411, 0.012, 0.682)
        g.box(canvas, x, -0.132, 2.814 - 0.028 * i, 0.351, 0.008, 0.079)
        for j in range(6):
            g.box(
                ink,
                x,
                -0.132,
                2.713 - 0.028 * i - 0.056 * j,
                0.291 - 0.014 * (j % 3),
                0.006,
                0.008,
            )
        g.ell(rose, x, -0.14, 2.911 - 0.028 * i, 0.018, 0.012, 0.018, 7)
    room.place("Ward   /   head rails and pinboard", g, 0, 5.097)
    g = Detail()
    for s in [-1, 1]:
        vs = []
        for j in range(43):
            for k in range(15):
                u, v = j / 42, k / 14
                vs.append(
                    (
                        s * (1.19 - u * (0.172 + 0.566 * v**3 + 0.211 * abs(v - 0.4))),
                        -0.063 * sin(26 * u + v) + 0.039 * cos(4 * v),
                        0.618 + v * 3.048 + 0.031 * cos(27 * u) * (1 - v),
                    )
                )
        g.add(
            pearl,
            vs,
            [
                (q, q + 1, q + 16, q + 15)
                for j in range(42)
                for k in range(14)
                for q in [15 * j + k]
            ],
            True,
        )
        g.rounded(sage, s * 1.1, 0, 1.745, 0.317, 0.241, 0.119, 0.068, 0.011)
    g.box(honey, 0, 0.034, 3.727, 2.931, 0.271, 0.124)
    g.box(birch, 0, 0.036, 0.492, 2.815, 0.369, 0.059)
    room.place("Ward   /   gathered white curtains", g, 3.543, 3.429, a=-pi / 2)
    room.place("Ward   /   gathered white curtains", g, 3.543, -2.573, a=-pi / 2)
    g = Detail()
    for j in range(2):
        for i in range(5):
            goods(
                g, -0.885 + j * 0.391 + i * 0.17, 0.083, 0.001, 3 * i + j, 3 if j else 1
            )
    room.place("Ward   /   supply jars", g, -3.391, -0.776, 0.9601, pi / 2)
