"""Desktop equipment and radio, publishing and analysis labs."""

from math import cos, pi, sin

from craft import iron, sage
from joinery import chair, chrome, ink, paper
from school_clubs.stage import blue, diffuser
from teaching.atelier import (
    Detail,
    aqua,
    bright,
    cabinet,
    case,
    graphite,
    honey,
    mint,
    navy,
    palette,
    pearl,
    pecan,
    porcelain,
    rose,
    spruce,
    stool,
    task_lamp,
    trestle,
    vellum,
    zinc,
)
from teaching.classwork import book, pencil


def terminal(n):
    g = Detail()
    g.rounded(zinc, 0, 0.157, 0.014, 0.277, 0.193, 0.028, 0.022, 0.004)
    g.box(zinc, 0, 0.184, 0.164, 0.085, 0.042, 0.301)
    g.face(iron, 0, 0.107, 0.334, 0.658, 0.399, 0.054, 0.025)
    g.face(blue, 0, 0.079, 0.343, 0.621, 0.336, 0.004, 0.011)
    g.box(ink, 0, 0.074, 0.479, 0.612, 0.003, 0.045)
    for i in range(10):
        g.box(
            aqua if i < n + 4 else rose,
            -0.169 + 0.019 * i,
            0.0755,
            0.204 + 0.046 * abs(sin(i * 0.681 + n)),
            0.013,
            0.004,
            0.092 * abs(sin(i * 0.681 + n)) + 0.003,
        )
        g.box(
            paper,
            0.179,
            0.0755,
            0.435 - 0.021 * i,
            0.162 - 0.019 * (i % 3),
            0.003,
            0.004,
        )
    g.sign(
        pearl,
        ("TRACK   /   1600", "STUDIO   /   04", "WEEKLY   /   17", "EVENTS   /   06")[
            n % 4
        ],
        -0.112,
        0.072,
        0.477,
        0.32,
        0.027,
    )
    # Tilt pivot, display status lamp and vents along the back of the panel.
    g.rod(iron, (0, 0.129, 0.312), (0, 0.194, 0.312), 0.061, 20)
    g.ell(aqua, 0.274, 0.079, 0.156, 0.006, 0.003, 0.002, 10)
    for j in range(21):
        g.box(graphite, (j - 10) * 0.021, 0.135, 0.465, 0.007, 0.003, 0.032)
    g.rounded(graphite, 0, -0.168, 0.018, 0.477, 0.16, 0.036, 0.012, 0.004, 2)
    for j in range(5):
        for i in range(16):
            if j == 0 and 4 <= i < 11:
                continue
            g.box(
                zinc, (i - 7.5) * 0.029, -0.219 + j * 0.026, 0.035, 0.023, 0.021, 0.009
            )
    g.box(zinc, -0.014, -0.219, 0.035, 0.19, 0.021, 0.009)
    g.ell(graphite, 0.318, -0.179, 0.024, 0.042, 0.062, 0.024, 9)
    g.pipe(
        iron,
        [
            (0.318, -0.139, 0.017),
            (0.407, 0.057, 0.013),
            (0.394, 0.268, 0.028),
            (0.151, 0.291, 0.022),
            (0, 0.165, 0.265),
        ],
        0.003,
        5,
    )
    return g


def paper_set(n):
    g = Detail()
    book(g, 0.111, 0.012, 0, 0.136, palette[n + 3], 0.043)
    g.box(vellum, -0.158, -0.039, 0.003, 0.249, 0.314, 0.006)
    g.box(paper, -0.166, -0.031, 0.006, 0.233, 0.301, 0.002)
    g.box(navy, -0.166, 0.08, 0.008, 0.19, 0.043, 0.002)
    for i in range(12):
        g.box(
            ink, -0.169, 0.051 - i * 0.017, 0.008, 0.133 + 0.021 * (i % 3), 0.001, 0.002
        )
    pencil(g, 0.023, -0.091, 0.013, 0.189, rose)
    g.turn(
        porcelain,
        0.339,
        0.123,
        [(0, 0.056), (0.018, 0.059), (0.125, 0.061), (0.127, 0.05), (0.087, 0.045)],
        16,
    )
    for k in range(6):
        g.rod(
            palette[k + n],
            (0.339, 0.123, 0.029),
            (0.339 + 0.057 * cos(k), 0.123 + 0.05 * sin(k), 0.204 + 0.026 * cos(k)),
            0.005,
            6,
        )
    return g


def charts():
    g = Detail()
    g.face(pecan, 0, 0, 0, 3.42, 1.863, 0.095, 0.106)
    g.face(porcelain, 0, -0.066, 0, 3.301, 1.75, 0.052, 0.079)
    for i in range(7):
        g.box(sage, 0.87, -0.1, 0.381 - i * 0.167, 1.206, 0.006, 0.008)
        g.box(
            palette[i],
            0.513 + 0.305 * sin(i),
            -0.106,
            0.454 - i * 0.167,
            0.283,
            0.006,
            0.079,
        )
        g.ell(
            rose if i % 2 else aqua,
            1.25,
            -0.113,
            0.454 - i * 0.167,
            0.046,
            0.006,
            0.046,
            10,
        )
    g.sign(navy, "WEEKLY    /    PROGRAM", 0.731, -0.115, 0.707, 1.264, 0.079)
    for j in range(3):
        r = 0.356 - 0.052 * j
        g.pipe(
            (mint, spruce, rose)[j],
            [
                (x + r * cos(t), -0.108, 0.039 + r * sin(t))
                for x, sg in [(-0.343, -1), (-1.027, 1)]
                for t in [sg * pi / 2 + pi * i / 24 for i in range(25)]
            ]
            + [(-0.343, -0.108, 0.039 - r)],
            0.012,
            7,
        )
    g.sign(spruce, "トレセン学園", -0.704, -0.12, 0.681, 1.084, 0.151)
    g.sign(ink, "TRAINING    CALENDAR", -0.729, -0.116, -0.642, 1.164, 0.076)
    g.box(zinc, 0, -0.106, -0.994, 3.413, 0.184, 0.042)
    for i in range(4):
        g.rod(
            palette[i],
            (-1.34 + 0.204 * i, -0.153, -0.954),
            (-1.184 + 0.204 * i, -0.153, -0.954),
            0.016,
        )
    return g


def speaker():
    g = Detail()
    g.rounded(pecan, 0, 0, 0.682, 0.597, 0.479, 1.349, 0.036, 0.014)
    g.face(graphite, 0, -0.244, 0.677, 0.559, 1.274, 0.023, 0.037)
    for z, r in [(0.383, 0.204), (0.906, 0.164), (1.191, 0.063)]:
        for i, m in enumerate([iron, zinc, graphite, navy]):
            g.rod(m, (0, -0.246, z), (0, -0.26 - i * 0.01, z), r * (1 - i * 0.094), 28)
        g.ell(graphite, 0, -0.302, z, r * 0.331, 0.033, r * 0.331, 12)
    return g


def lab(r, n):
    for side in (-1, 1):
        for j in range(3 if n != 3 else 2):
            x = side * (2.027 if n == 1 else 1.678)
            y = -2.402 + j * 2.151
            r.place("Media   /   workstation", trestle, x, y, 0.009, key="trestle")
            r.place(
                "Operator seat",
                chair,
                x,
                y - 0.803,
                0.009,
                pi / 2 - 0.058 * side,
                key="recital",
            )
            r.place(
                "Monitor, leads and keyboard",
                lambda: terminal(n),
                x - 0.239,
                y,
                0.7771,
                key=("terminal", n),
            )
            r.place(
                "Notepad and pencils",
                lambda j=j: paper_set(j),
                x + 0.503,
                y,
                0.78,
                0.021 * side,
                key=("papers", j),
            )
            r.place(
                "Folded lamp",
                task_lamp,
                x - 0.733,
                y + 0.207,
                0.7771,
                -pi / 2 - 0.03 * j,
                key="desk-light",
            )
    if n == 1:
        for i in range(5):
            r.place(
                "Sound   /   acoustic strips",
                diffuser,
                (i - 2) * 1.444,
                4.972,
                1.715,
                key="slats",
            ).scale.x = 0.904
        g = Detail()
        g.rounded(graphite, 0, 0, 0.058, 1.386, 0.697, 0.115, 0.036, 0.013)
        for j in range(18):
            x = (j - 8.5) * 0.068
            g.box(zinc, x, -0.129, 0.118, 0.006, 0.298, 0.006)
            g.box(
                porcelain, x, -0.132 + 0.096 * sin(j * 1.7), 0.137, 0.044, 0.081, 0.032
            )
            for i in range(4):
                g.turn(
                    (aqua, rose, ink, bright)[i],
                    x,
                    0.065 + 0.068 * i,
                    [(0.112, 0.022), (0.138, 0.022)],
                    9,
                )
        for x in [-0.867, 0.867]:
            g.turn(
                iron, x, 0, [(0, 0.062), (0.042, 0.067), (0.049, 0.017), (0.477, 0.017)]
            )
            g.rod(iron, (x, 0, 0.377), (x * 0.6, -0.314, 0.64), 0.016)
            g.ell(graphite, x * 0.6, -0.314, 0.64, 0.069, 0.057, 0.084, 9)
            g.rod(chrome, (x * 0.6, -0.314, 0.612), (x * 0.6, -0.314, 0.623), 0.069)
        # Four felt pads under the studio trestle. The console and desk
        # share a centreline, 769 mm apart.
        for x in (-0.816, 0.816):
            for y in (-0.37, 0.37):
                g.turn(graphite, x, y, [(-0.77, 0.046), (-0.769, 0.046)], 10, flat_caps=True)
        r.place("Mixing console   /   eighteen channels", g, 0.0, 1.916, 0.779)
        r.place("Studio desk", trestle, 0, 1.916, 0.01, key="trestle")
        r.place("Sound engineer", stool, 0, 1.11, 0.011, key="seat")
        for s in [-1, 1]:
            r.place(
                "Studio monitors",
                speaker,
                s * 2.064,
                3.771,
                0.011,
                s * 0.209,
                key="speaker",
            )
    else:
        r.place("Training calendar", charts, 0, 4.985, 1.998, key="calendar")
        for s in [-1, 1]:
            r.place(
                "Paper archives",
                lambda: case(1.467, 2.311, 6, "archive", n),
                s * 2.743,
                4.744,
                0.012,
                key=("files", n),
            )
            r.place(
                "Record drawers",
                lambda: cabinet(1.765, 0.683, 0.933, honey, 3, True),
                s * 0.913,
                4.545,
                0.012,
                key="drawer",
            )
