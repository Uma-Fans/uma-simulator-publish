"""Trainer meeting table, folding chairs and pinboard."""

from math import cos, pi, sin, tau

from craft import Mesh, bronze, instance, iron, oak, trim
from east_return.fittings import (
    attach,
    chrome,
    indigo,
    ink,
    maple,
    marks,
    orchid,
    pad,
    pen,
    piping,
    point,
    report,
    rng,
    rose,
    screen,
    sky,
    soft,
    trainer,
    wire_blue,
)
from east_return.trainer import PARQUET, caster, mug, stationery
from teaching.rooms import paper, steel, text


def folding_chairs():
    # One linked bent-steel frame. The seat pivots at the joint and the wider
    # frame clears the narrower one when the chair folds.
    g = Mesh()
    runner = PARQUET + 0.018
    for t in (-1, 1):
        y = 0.241 * t
        g.rod(ink, (-0.252, y, 0.062), (0.323, y, 0.897), 0.014, 10)
        g.rod(ink, (0.265, 0.215 * t, 0.062), (-0.197, 0.215 * t, 0.439), 0.014, 10)
        g.rod(ink, (-0.22, 0.211 * t, 0.426), (0.209, 0.211 * t, 0.426), 0.018, 10)
        # One hinge through both tube axes and a second at the seat bracket.
        for x, z in [(-0.066, 0.332), (-0.001, 0.426)]:
            g.rod(chrome, (x, 0.194 * t, z), (x, 0.259 * t, z), 0.02, 12)
            g.rod(soft, (x, 0.259 * t, z), (x, 0.263 * t, z), 0.011, 10)
        g.rod(ink, (-0.066, 0.204 * t, 0.332), (0.086, 0.204 * t, 0.426), 0.009, 9)
        for x in (-0.19, 0.198):
            g.box(screen, x, y * 0.91, 0.426, 0.047, 0.048, 0.034)
        for x0, yt, sgn in [(-0.268, 0.241, 1), (0.278, 0.215, -1)]:
            curve = []
            for i in range(9):
                a = pi * i / 16
                curve.append(
                    (
                        x0 + 0.016 * sgn * (1 - cos(a)),
                        t * (yt - 0.039 + 0.039 * sin(a)),
                        runner + (0.069 - runner) * (1 - cos(a)),
                    )
                )
            piping(g, ink, curve, 0.014)
            g.rod(soft, (x0, 0.088 * t, runner), (x0, 0.139 * t, runner), 0.018, 16)
    for x, span in [(-0.268, 0.203), (0.278, 0.177)]:
        g.rod(ink, (x, -span, runner), (x, span, runner), 0.014)
    g.rod(ink, (0.206, -0.224, 0.428), (0.206, 0.224, 0.428), 0.016)
    pad(g, screen, (0, 0, 0.436), (0.45, 0.458, 0.035), ink)
    pad(g, indigo, (-0.006, 0, 0.468), (0.457, 0.464, 0.062), wire_blue)
    pad(g, screen, (0.294, 0, 0.836), (0.509, 0.219, 0.058), ink, True)
    pad(g, indigo, (0.271, 0, 0.836), (0.487, 0.203, 0.051), wire_blue, True)
    for s in (-1, 1):
        g.rod(chrome, (0.309, 0.19 * s, 0.836), (0.334, 0.19 * s, 0.836), 0.011, 9)
    # Towel over the chair back with deep gravity folds and a woven stripe.
    towel = Mesh()
    tpath = [
        (0.238, 0.673),
        (0.229, 0.755),
        (0.225, 0.855),
        (0.228, 0.924),
        (0.238, 0.947),
        (0.251, 0.963),
        (0.299, 0.965),
        (0.321, 0.953),
        (0.336, 0.922),
        (0.348, 0.854),
        (0.36, 0.697),
        (0.372, 0.654),
        (0.379, 0.629),
        (0.39, 0.551),
    ]
    verts = []
    for j, (x, z) in enumerate(tpath):
        for i in range(21):
            u = i / 20
            verts.append(
                (
                    x + 0.012 * sin(5 * pi * u) + 0.006 * cos(9 * pi * u),
                    0.273 * (u - 0.5),
                    z + 0.009 * sin(4 * pi * u) - u * 0.013,
                )
            )
    for i in range(len(tpath) - 1):
        color = rose if i == 11 else orchid
        towel.add(color, verts[i * 21 : (i + 2) * 21], [(j, j + 1, j + 22, j + 21) for j in range(20)], True)
    template = None
    for side in (-1, 1):
        for i in range(3):
            x, y = 50.738 + side * 1.036, 101.32 + 0.839 * i
            if side < 0 and i == 0:
                y += 0.092  # Space for the drawer pedestal.
            a = (pi if side < 0 else 0) + rng.uniform(-0.18, 0.19)
            if template is None:
                template = attach(
                    g, trainer, 'Folding chair   /   padded seat and tubular frame', x, y, turn=a, r=0
                )
            else:
                instance(template, template.name, point(trainer, x, y, 0), a, trainer)
            if i == 0 and side == 1:
                attach(towel, trainer, 'Trainer   /   team towel', x, y, turn=a, r=0)


def meeting_area():
    g = Mesh()
    g.box(maple, 0, 0, 0.785, 1.13, 2.484, 0.043)
    g.box(oak, 0, 0, 0.76, 1.107, 2.443, 0.013)
    for s in (-1, 1):
        y = s * 1.013
        g.box(ink, 0, y, 0.114, 1.087, 0.081, 0.062)
        g.box(steel, 0, y, 0.425, 0.083, 0.093, 0.614)
        g.box(ink, 0, y, 0.717, 1.054, 0.089, 0.069)
        g.box(ink, 0, y, 0.402, 0.097, 0.104, 0.074)
        g.box(chrome, 0, y, 0.159, 0.091, 0.105, 0.019)
        for t in (-1, 1):
            g.box(soft, 0.539 * t, y, 0.115, 0.033, 0.09, 0.058)
            caster(g, t * 0.475, y, 0.094)
            g.rod(chrome, (0.044 * t, y, 0.559), (0.279 * t, y, 0.693), 0.016)
            g.rod(chrome, (0.079 * t, y + 0.052, 0.713), (0.079 * t, y - 0.052, 0.713), 0.014)
        g.box(ink, 0.409 * s, 0, 0.737, 0.049, 2.142, 0.04)
    g.box(ink, 0, 0, 0.402, 0.054, 2.033, 0.058)
    attach(g, trainer, 'Team   /   maple conference table on locking casters', 50.738, 102.189, r=0.004)
    g = Mesh()
    report(g, -0.028, -0.801, 0.807)
    g.rod(pen, (0.143, -0.885, 0.813), (0.183, -0.727, 0.813), 0.006)
    g.rod(chrome, (0.183, -0.727, 0.813), (0.187, -0.711, 0.813), 0.006, 9, 0.001)
    for i, (x, y) in enumerate([(0.263, 0.23), (0.046, 0.41), (-0.348, 0.679)]):
        g.turn(
            sky,
            x,
            y,
            [
                (0.807, 0.038),
                (0.815, 0.049),
                (0.833, 0.051),
                (0.842, 0.047),
                (0.854, 0.051),
                (0.988, 0.051),
                (0.994, 0.048),
                (1.011, 0.051),
                (1.038, 0.048),
                (1.075, 0.025),
                (1.098, 0.023),
            ],
        )
        g.turn(marks[[5, 3, 2][i]], x, y, [(0.865, 0.052), (0.969, 0.052)])
        g.turn(trim, x, y, [(0.945, 0.0521), (0.955, 0.0521)])
        g.turn(indigo, x, y, [(1.082, 0.028), (1.111, 0.028), (1.114, 0.026)])
        for k in range(12):
            a = k * tau / 12
            g.rod(
                wire_blue,
                (x + 0.028 * cos(a), y + 0.028 * sin(a), 1.086),
                (x + 0.028 * cos(a), y + 0.028 * sin(a), 1.11),
                0.00098,
                5,
            )
    mug(g, 0.353, 0.786, 0.807)
    stationery(g, 0.317, -0.191, 0.807)
    # A mechanical stopwatch, neck cord and crown.
    x, y, z = -0.252, 0.366, 0.807
    piping(
        g,
        soft,
        [
            (
                x + 0.108 * sin(tau * i / 48),
                y - 0.192 + 0.168 * cos(tau * i / 48),
                z + 0.006 + 0.009 * cos(pi * i / 24) ** 8,
            )
            for i in range(49)
        ],
        0.0035,
    )
    g.turn(chrome, x, y, [(z, 0.038), (z + 0.006, 0.044), (z + 0.021, 0.044), (z + 0.024, 0.039)])
    g.turn(trim, x, y, [(z + 0.023, 0.037), (z + 0.025, 0.037)])
    for i in range(24):
        a = i * tau / 24
        g.box(iron, x + 0.031 * cos(a), y + 0.031 * sin(a), z + 0.026, 0.007, 0.0017, 0.001, a)
    g.rod(marks[1], (x, y, z + 0.027), (x + 0.018, y + 0.022, z + 0.027), 0.0018)
    g.rod(chrome, (x, y + 0.041, z + 0.014), (x, y + 0.052, z + 0.014), 0.006)
    g.rod(soft, (x, y + 0.051, z + 0.014), (x, y + 0.059, z + 0.014), 0.009)
    attach(g, trainer, 'Team   /   training records, stopwatch and bottles', 50.738, 102.189, r=0.0007)
    folding_chairs()
    g = Mesh()
    g.box(indigo, 0, 0, 0.237, 0.639, 0.352, 0.404)
    g.box(sky, 0, 0, 0.442, 0.654, 0.369, 0.069)
    g.box(soft, 0, 0, 0.408, 0.642, 0.363, 0.022)
    # Clear the raised diamond inlay. Four pads land on the lower field.
    g.box(ink, 0, 0, 0.039, 0.609, 0.34, 0.034)
    for s in (-1, 1):
        for y in (-0.15, 0.096):
            g.turn(soft, s * 0.16, y, [(0.007, 0.015), (0.022, 0.017)], 10, flat_caps=True)
    # A spring lever, valve and union feed the downturned drinking spout.
    g.rod(soft, (0, -0.176, 0.19), (0, -0.187, 0.19), 0.041, 16, flat_caps=True)
    g.rod(chrome, (0, -0.187, 0.19), (0, -0.202, 0.19), 0.037, 16, 0.026, flat_caps=True)
    g.rod(trim, (0, -0.202, 0.19), (0, -0.242, 0.19), 0.016, 12, flat_caps=True)
    g.turn(chrome, 0, -0.237, [(0.146, 0.014), (0.155, 0.018), (0.19, 0.018), (0.21, 0.014)], 12, flat_caps=True)
    g.turn(ink, 0, -0.237, [(0.145, 0.009), (0.147, 0.009)], 12, flat_caps=True)
    g.box(chrome, 0, -0.237, 0.219, 0.014, 0.012, 0.027)
    g.box(trim, 0, -0.252, 0.235, 0.046, 0.051, 0.014)
    for s in (-1, 1):
        g.box(steel, s * 0.247, 0, 0.257, 0.031, 0.381, 0.431)
        g.box(trim, s * 0.247, -0.195, 0.402, 0.059, 0.024, 0.062)
    piping(
        g,
        chrome,
        [
            (-0.174, 0, 0.453),
            (-0.164, 0, 0.528),
            (-0.148, 0, 0.541),
            (0.148, 0, 0.541),
            (0.164, 0, 0.528),
            (0.174, 0, 0.453),
        ],
        0.011,
    )
    g.rod(ink, (-0.109, 0, 0.541), (0.109, 0, 0.541), 0.018)
    for s in (-1, 1):
        g.rod(chrome, (s * 0.109, 0, 0.541), (s * 0.116, 0, 0.541), 0.021, 12, flat_caps=True)
    attach(g, trainer, 'Equipment   /   cooler', 52.628, 106.152, r=0.006).modifiers['Edge highlights'].segments = 1


def board():
    g = Mesh()
    g.box(ink, 0, 0, 1.488, 2.637, 0.094, 1.528)
    g.box(trim, 0, -0.054, 1.487, 2.558, 0.038, 1.446)
    for side in (-1, 1):
        g.box(chrome, side * 1.297, -0.044, 1.489, 0.032, 0.062, 1.484)
        g.box(chrome, 0, -0.044, 1.489 + side * 0.74, 2.607, 0.062, 0.032)
        x = side * 1.32
        g.box(ink, x, 0, 0.846, 0.042, 0.071, 1.539)
        g.box(ink, x, 0, 0.111, 0.07, 0.731, 0.059)
        g.rod(chrome, (x, 0, 1.481), (side * 1.332, 0, 1.481), 0.067, 12)
        g.rod(soft, (side * 1.332, 0, 1.481), (side * 1.398, 0, 1.481), 0.051, 12)
        for t in (-1, 1):
            g.box(screen, side * 1.287, -0.042, 1.489 + t * 0.731, 0.078, 0.072, 0.077)
            caster(g, x, t * 0.289, 0.098)
            g.box(soft, x, t * 0.353, 0.111, 0.074, 0.042, 0.064)
            g.rod(chrome, (x, 0, 0.288), (x, t * 0.17, 0.115), 0.012)
    g.box(ink, 0, 0, 0.541, 2.658, 0.043, 0.037)
    g.box(chrome, 0, -0.118, 0.739, 2.597, 0.167, 0.027)
    g.box(ink, 0, -0.199, 0.759, 2.597, 0.013, 0.039)
    for i, c in enumerate(marks[:4]):
        x = -1.059 + i * 0.237
        g.rod(paper, (x, -0.132, 0.771), (x + 0.127, -0.132, 0.771), 0.016)
        g.rod(c, (x, -0.132, 0.771), (x + 0.038, -0.132, 0.771), 0.018)
        g.rod(c, (x + 0.117, -0.132, 0.771), (x + 0.131, -0.132, 0.771), 0.018)
    g.box(screen, 0.806, -0.134, 0.778, 0.17, 0.084, 0.052)
    g.box(sky, 0.806, -0.134, 0.807, 0.166, 0.082, 0.011)
    attach(g, trainer, 'Rolling whiteboard   /   metal frame, markers and eraser', 51.297, 105.546, r=0.002)
    g = Mesh()

    def stroke(c, coords, r=0.008):
        piping(g, c, [(x, -0.076, z) for x, z in coords], r)

    def label(content, x, z, h, c):
        text(trainer, content, (51.297 + x, 105.464, z + 0.12), 0, h, c, 0.0008)

    # Hand-drawn lanes jitter gently around the curves in the same colors as the art.
    for i, c in enumerate([marks[1], marks[1], marks[0], marks[0], marks[0]]):
        r = 0.217 + 0.033 * i
        pts = []
        for side in (1, -1):
            a = 0 if side == 1 else pi
            for j in range(33):
                t = a + pi * (j / 32 - 0.5)
                pts.append(
                    (
                        side * 0.529 + (r + 0.004 * sin(10 * t + i)) * cos(t),
                        1.505 + (r + 0.004 * cos(14 * t + i)) * sin(t),
                    )
                )
            for j in range(21):
                pts.append((side * (0.529 - j * 0.0499), 1.505 + side * (r + 0.006 * sin(2 * j + i))))
        stroke(c, pts + [pts[0]], 0.0085)
    label('TRAINING   /   1200 m', 0, 2.051, 0.105, marks[1])
    label('400', -0.3, 1.604, 0.068, marks[0])
    label('800', 0.0, 1.604, 0.068, marks[0])
    label('1200', 0.299, 1.604, 0.068, marks[0])
    label('START', -0.449, 1.077, 0.057, ink)
    label('FINISH', 0.473, 1.077, 0.057, ink)
    for j in range(12):
        h = 0.038 + 0.118 * (j / 11) ** 1.7
        g.box(marks[1 if j >= 8 else 0], (j - 5.5) * 0.078, -0.076, 1.344 + h / 2, 0.045, 0.004, h)
    stroke(ink, [(-0.493, 1.327), (0.493, 1.327)], 0.004)
    for s in (-1, 1):
        stroke(ink, [(s * 0.465, 1.14), (s * 0.465, 1.309)], 0.006)
        for j in range(3):
            x = s * (1.131 - 0.098 * j)
            g.rod(marks[(j + (s + 1) * 2) % 6], (x, -0.073, 2.099), (x, -0.091, 2.099), 0.026, 14)
        for j in range(2):
            x = s * (0.791 + 0.304 * j)
            z = 1.029 + 0.175 * j
            stroke(
                marks[0],
                [
                    (x - 0.064, z),
                    (x - 0.011, z + 0.012),
                    (x, z + 0.104),
                    (x + 0.016, z + 0.013),
                    (x + 0.067, z),
                    (x + 0.012, z - 0.015),
                    (x, z - 0.104),
                    (x - 0.012, z - 0.015),
                    (x - 0.064, z),
                ],
                0.006,
            )
        c = marks[0 if s < 0 else 1]
        g.arch(c, s * 1.018, -0.077, 1.879, 0.091, 0.117, 0.021, 0.005, 23, 0.812 * pi, 2.192 * pi)
        for t in (-1, 1):
            stroke(c, [(s * 1.018 + t * 0.064, 1.938), (s * 1.018 + t * 0.111, 1.962)], 0.011)
    for i in range(7):
        x = -0.531 + 0.175 * i
        z = 0.934 + 0.021 * sin(i * 2.44)
        t = [tau * j / 36 for j in range(37)]
        heart = [
            (x + 0.052 * sin(a) ** 3, z + 0.0034 * (13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)))
            for a in t
        ]
        g.add(
            marks[[1, 4, 0, 1, 4, 0, 1][i]], [(x, -0.076, z) for x, z in heart[:-1]], [tuple(reversed(range(36)))]
        )
    for x, z in [(-1.02, 1.483), (0.706, 1.999), (1.067, 1.529)]:
        stroke(marks[2], [(x - 0.036, z - 0.063), (x + 0.043, z), (x - 0.036, z + 0.063)], 0.014)
    attach(g, trainer, 'Course diagram   /   pacing targets and magnetic buttons', 51.297, 105.546, r=0)
    for i, (x, z, c) in enumerate([(49.519, 2.572, marks[0]), (51.422, 2.691, marks[1])]):
        g = Mesh()
        g.box(c, 0, 0, 0, 1.201, 0.018, 0.785)
        for j in range(5):
            b = -0.088 if i == 0 else 0.088
            g.polygon(
                marks[2 if j % 2 else 4],
                [
                    (-0.164, (j - 2) * 0.063 - b),
                    (0.579, (j - 2) * 0.063 + b),
                    (0.579, (j - 2) * 0.063 + b + 0.021),
                    (-0.164, (j - 2) * 0.063 - b + 0.021),
                ],
                -0.013,
                0.002,
            )
        g.arch(paper, -0.309, -0.037, 0, 0.163, 0.179, 0.046, 0.014, 18, 0.167 * pi, 1.851 * pi)
        for s in (-1, 1):
            for t in (-1, 1):
                g.rod(bronze, (s * 0.55, -0.006, t * 0.35), (s * 0.55, -0.021, t * 0.35), 0.014, 9)
        attach(g, trainer, 'Training pennant', x, 106.654, z, r=0)
        text(trainer, ('SUMMER', 'TRACEN')[i], (x + 0.132, 106.612, z + 0.293), 0, 0.109, paper)
