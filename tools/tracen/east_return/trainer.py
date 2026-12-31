"""Trainer office envelope, cupboards, desk and chair."""

from itertools import pairwise
from math import cos, exp, pi, sin, tau

from craft import Mesh, bronze, gold, iron, ivory, lamp, lime, oak, teak, trim
from east_return.fittings import (
    attach,
    carve,
    chrome,
    curtains,
    figured,
    glazed,
    glow,
    hide,
    indigo,
    ink,
    maple,
    marks,
    pad,
    pen,
    piping,
    potted,
    report,
    rng,
    screen,
    sky,
    soft,
    spruce,
    stile,
    trainer,
    walnut,
    wire_blue,
)
from teaching.rooms import blonde, books, grille, lit, paper, steel

PARQUET = 0.007


def inlaid_tile(g, i, j):
    """One flush marquetry panel. No stacked boxes under the inlay."""
    x, y = 45.707 + i * 0.662, 96.716 + j * 0.646
    field = walnut if (i * j) % 4 == 2 else oak

    def strip(material, left, right, bottom, top, angle=0):
        c, s = cos(angle), sin(angle)
        g.add(material, [
            (x + u * c - v * s, y + u * s + v * c, PARQUET)
            for u, v in ((left, bottom), (right, bottom), (right, top), (left, top))
        ], [(0, 1, 2, 3)])

    for k in range(4):
        a = k * pi / 2
        w, h = (0.331, 0.323) if k % 2 == 0 else (0.323, 0.331)
        strip(field, 0.317, w, -0.317, h, a)
        strip(blonde, 0.265, 0.317, -0.265, 0.317, a)
        strip(field, 0.25, 0.265, -0.25, 0.265, a)
        # Frame the 45-degree diamond with triangular spandrels.
        c, s = cos(a) * 0.25, sin(a) * 0.25
        g.add(field, [(x + u, y + v, PARQUET) for u, v in
                      ((c, s), (c - s, s + c), (-s, c))], [(0, 1, 2)])
        edge = 0.25 / 2**0.5
        strip(walnut, 0.167, edge, -0.167, edge, a + pi / 4)
    for k in range(3):
        material = oak if (k + i + j) % 7 == 0 else blonde
        strip(material, (k - 1.5) * 0.334 / 3, (k - 0.5) * 0.334 / 3, -0.167, 0.167, pi / 4)


def trainer_shell():
    g = Mesh()
    g.box(lime, 49.39, 106.748, 2.21, 7.91, 0.021, 3.786)
    for z, w, m in [(0.12, 0.22, teak), (0.824, 0.079, walnut), (3.24, 0.068, teak), (4.01, 0.182, ivory)]:
        g.box(m, 49.39, 106.692, z, 7.91, 0.115, w)
        g.box(m, 53.292, 100.127, z, 0.109, 7.38, w)
    g.box(spruce, 49.39, 106.704, 0.472, 7.91, 0.105, 0.648)
    for y0, y1 in [(96.35, 98.03), (99.97, 104.03), (105.97, 106.74)]:
        g.box(lime, 45.391, (y0 + y1) / 2, 2.08, 0.086, y1 - y0, 4.135)
    for xx in (47.76, 51.14):
        for yy in (98.12, 101.53, 104.95):
            g.turn(iron, xx, yy, [(3.94, 0.083), (4.114, 0.083)])
            g.rod(iron, (xx, yy, 3.959), (xx, yy, 3.42), 0.016)
            g.turn(screen, xx, yy, [(3.31, 0.362), (3.324, 0.368), (3.535, 0.041)])
            g.turn(lit, xx, yy, [(3.296, 0.349), (3.309, 0.35)])
            glow(trainer, xx, yy, 3.225, 93, 1.74)
    for y in (96.526, 102.04, 106.68):
        g.box(lime, 49.39, y, 3.982, 7.91, 0.29, 0.268)
        g.box(ivory, 45.57, y, 3.759, 0.401, 0.293, 0.621)
        g.box(ivory, 53.10, y, 3.759, 0.411, 0.293, 0.621)
    for x in (45.49, 53.21):
        g.box(ivory, x, 101.577, 4.01, 0.236, 10.31, 0.21)
        g.box(teak, x, 101.577, 3.797, 0.108, 10.31, 0.051)
    for i in range(45):
        g.box(walnut, 45.441, 96.543 + 0.227 * i, 0.221, 0.121, 0.221, 0.442)
    g.box(oak, 45.469, 101.58, 0.461, 0.18, 10.34, 0.052)
    g.box(teak, 45.466, 101.58, 0.093, 0.149, 10.34, 0.18)
    attach(g, trainer, 'Trainer   /   paneled walls and pendants', r=0.003)
    floor = Mesh()
    for i in range(12):
        for j in range(16):
            inlaid_tile(floor, i, j)
    attach(floor, trainer, 'Trainer   /   parquet diamonds', r=0)
    for y in (99, 105):
        curtains(trainer, 45.599, y, 1.161, 0.54, 3.72, sky, pi / 2)
    curtains(trainer, 48, 96.51, 1.16, 0.54, 3.72, sky, pi)
    potted(trainer, 46.488, 99.731, 1.92)


def cupboards():
    g = Mesh()
    for b in range(3):
        X = b * 1.383
        body = steel if b < 2 else oak
        g.box(body, X, 0.19, 1.121, 1.38, 0.078, 2.242)
        for x in (-0.653, 0.653):
            g.box(body, X + x, 0, 1.129, 0.072, 0.544, 2.258)
        for z in (0.089, 0.867, 1.318, 1.764, 2.213):
            g.box(body, X, 0, z, 1.316, 0.556, 0.068)
        for j in range(3):
            z = 0.905 + j * 0.446
            for t in range(12):
                c = X + (t - 5.5) * 0.099
                h = rng.uniform(0.284, 0.391)
                cloth = rng.choice(books)
                g.box(cloth, c, -0.03, z + h * 0.5, 0.091, 0.368, h)
                g.box(paper, c, -0.217, z + 0.122, 0.059, 0.01, 0.134)
                g.rod(iron, (c, -0.216, z + 0.038), (c, -0.224, z + 0.038), 0.013, 8)
                for k in range(3):
                    g.box(ink, c, -0.223, z + 0.103 + k * 0.018, 0.042 - 0.008 * (k % 2), 0.002, 0.005)
                g.box(cloth, c, -0.225, z + 0.167, 0.048, 0.002, 0.012)
        for s in (-1, 1):
            g.box(body, X + s * 0.316, -0.26, 0.48, 0.623, 0.051, 0.736)
            g.box(iron, X + s * 0.066, -0.307, 0.517, 0.024, 0.051, 0.122)
            if b < 2:
                g.box(body, X + s * 0.021, -0.285, 1.538, 0.034, 0.039, 1.282)
                g.box(glazed, X + s * 0.32, -0.257, 1.539, 0.614, 0.009, 1.287)
                g.box(ink, X + s * 0.09, -0.281, 1.357, 0.021, 0.032, 0.144)
                g.box(chrome, X + s * 0.09, -0.298, 1.357, 0.013, 0.015, 0.127)
            g.box(ink, X + s * 0.329, -0.288, 0.662, 0.158, 0.009, 0.069)
            g.box(paper, X + s * 0.329, -0.294, 0.662, 0.131, 0.002, 0.048)
        for t in (-1, 1):
            height = rng.uniform(0.143, 0.336)
            g.box(rng.choice([paper, grille, books[4]]), X + t * 0.32, 0, 2.25 + height * 0.5, 0.579, 0.48, height)
            g.box(paper, X + t * 0.32, -0.245, 2.25 + height * 0.6, 0.221, 0.012, 0.071)
            g.box(blonde, X + t * 0.32, 0, 2.25 + height, 0.601, 0.493, 0.046)
    attach(g, trainer, 'Training records   /   folders, boxes and register', 46.325, 106.341, r=0.004)


def mug(g, x, y, z):
    g.turn(paper, x, y, [(z, 0.036), (z + 0.107, 0.049), (z + 0.108, 0.044)])
    g.turn(teak, x, y, [(z + 0.107, 0.043), (z + 0.109, 0.043)])
    g.arch(paper, x + 0.047, y, z + 0.057, 0.032, 0.036, 0.009, 0.013, 12, -pi / 2, pi / 2)


def stationery(g, x, y, z, with_pen=True):
    g.turn(
        indigo, x, y, [(z, 0.043), (z + 0.008, 0.045), (z + 0.109, 0.053), (z + 0.112, 0.049), (z + 0.023, 0.04)]
    )
    g.turn(chrome, x, y, [(z + 0.103, 0.054), (z + 0.109, 0.054)])
    g.turn(soft, x, y, [(z + 0.087, 0.05), (z + 0.089, 0.05)])
    for i in range(7):
        ang = i * 2.4
        dx = 0.074 * cos(ang)
        dy = 0.074 * sin(ang)
        height = 0.172 + i * 0.007
        g.rod(marks[i % 6], (x, y, z + 0.014), (x + dx, y + dy, z + height), 0.006, 7)
        g.rod(
            maple,
            (x + dx, y + dy, z + height),
            (x + 1.063 * dx, y + 1.063 * dy, z + height + 0.014),
            0.006,
            7,
            0.001,
        )
        g.rod(
            soft,
            (x + 1.048 * dx, y + 1.048 * dy, z + height + 0.011),
            (x + 1.07 * dx, y + 1.07 * dy, z + height + 0.016),
            0.0014,
            7,
            0.0005,
        )
    for j in range(4):
        g.box(paper, x - 0.381, y, z + 0.004 + 0.002 * j, 0.233, 0.314, 0.002, -0.1 - 0.022 * j)
    if with_pen:
        for row in range(9):
            g.box(
                grille,
                x - 0.395 - 0.002 * row,
                y + 0.094 - 0.019 * row,
                z + 0.0114,
                0.141 - 0.018 * (row % 3),
                0.001,
                0.0007,
                -0.122,
            )
        g.rod(ink, (x - 0.348, y - 0.097, z + 0.017), (x - 0.303, y + 0.081, z + 0.017), 0.006)
        g.rod(chrome, (x - 0.303, y + 0.081, z + 0.017), (x - 0.3, y + 0.093, z + 0.017), 0.006, 8, 0.0008)


def caster(g, x, y, top):
    # Twin tyres around a swivelling stem and steel axle.
    r = 0.029
    axle = PARQUET + r
    g.turn(chrome, x, y, [(axle, 0.009), (0.059, 0.009), (0.062, 0.017), (top + 0.007, 0.017)], 12)
    g.rod(ink, (x - 0.0228, y, axle), (x + 0.0228, y, axle), 0.016, 10)
    for sign in (-1, 1):
        g.rod(soft, (x + 0.006 * sign, y, axle), (x + 0.022 * sign, y, axle), r, 16)
        g.rod(chrome, (x + 0.022 * sign, y, axle), (x + 0.024 * sign, y, axle), 0.015, 12)
        g.rod(screen, (x + 0.024 * sign, y, axle), (x + 0.026 * sign, y, axle), 0.0075, 10)


def swivel():
    g = Mesh()
    g.turn(
        screen,
        0,
        0,
        [(0.091, 0.051), (0.168, 0.065), (0.188, 0.048), (0.243, 0.041), (0.271, 0.044), (0.301, 0.039)],
    )
    g.turn(chrome, 0, 0, [(0.293, 0.031), (0.389, 0.031)])
    g.turn(soft, 0, 0, [(0.38, 0.059), (0.414, 0.172), (0.432, 0.19)])
    for i in range(5):
        a = tau * i / 5
        x, y = 0.356 * cos(a), 0.356 * sin(a)
        caster(g, x, y, 0.116)
        g.rod(screen, (0, 0, 0.158), (x, y, 0.109), 0.037, 10, 0.022)
        g.rod(chrome, (0, 0, 0.176), (x, y, 0.124), 0.018, 10, 0.011)
        g.ell(soft, x, y, 0.105, 0.024, 0.024, 0.022, 7)
    piping(
        g,
        chrome,
        [
            (0, 0.01, 0.397),
            (0.11, 0.168, 0.401),
            (0.11, 0.262, 0.446),
            (0.11, 0.289, 0.633),
            (0.094, 0.324, 0.785),
        ],
        0.022,
    )
    piping(
        g,
        chrome,
        [
            (0, 0.01, 0.397),
            (-0.11, 0.168, 0.401),
            (-0.11, 0.262, 0.446),
            (-0.11, 0.289, 0.633),
            (-0.094, 0.324, 0.785),
        ],
        0.022,
    )
    g.rod(chrome, (0.065, 0, 0.381), (0.331, -0.024, 0.359), 0.009)
    g.ell(screen, 0.343, -0.024, 0.359, 0.054, 0.023, 0.019, 8)
    pad(g, screen, (0, 0, 0.442), (0.564, 0.532, 0.056), soft)
    pad(g, indigo, (0, 0, 0.493), (0.58, 0.551, 0.102), wire_blue)
    # Tilted, curved lumbar support. The same raised cord runs around both pads.
    back = Mesh()
    pad(back, screen, (0, 0, 0), (0.573, 0.605, 0.082), soft, True)
    pad(back, indigo, (0.036, 0, 0), (0.548, 0.583, 0.098), wire_blue, True)
    coords = []
    for x, y, z in back.v:
        bow = 0.064 * (y / 0.273) ** 2 + 0.044 * exp(-(((z + 0.14) / 0.084) ** 2))
        coords.append((y, 0.317 + 0.147 * z - bow - x, 0.911 + z))
    back.v = coords
    attach(back, trainer, 'Trainer   /   curved lumbar backrest', 47.841, 101.512, turn=-0.127, r=0)
    for side in (-1, 1):
        u = side * 0.326
        piping(g, screen, [(0, 0, 0.409), (0.282 * side, 0, 0.415), (u, 0, 0.439), (u, 0, 0.67)], 0.023)
        pad(g, soft, (u, 0, 0.674), (0.079, 0.344, 0.045), screen)
    attach(g, trainer, 'Trainer   /   upholstered swivel chair and casters', 47.841, 101.512, turn=-0.127, r=0)


def laptop():
    g = Mesh()
    g.box(screen, 0, 0, 0.011, 0.437, 0.287, 0.018)
    g.box(chrome, 0, 0, 0.019, 0.431, 0.282, 0.006)
    g.box(screen, 0, 0.095, 0.022, 0.131, 0.079, 0.001)
    g.box(grille, 0, 0.095, 0.023, 0.128, 0.076, 0.001)
    for x in (-0.194, 0.194):
        for i in range(14):
            g.box(ink, x, -0.101 + 0.01 * i, 0.022, 0.017, 0.002, 0.001)
    g.rod(screen, (-0.182, -0.139, 0.027), (0.182, -0.139, 0.027), 0.009, 14)
    for row in range(6):
        for i in range(14):
            if row == 5 and 3 < i < 10:
                continue
            x = (i - 6.5) * 0.0246
            w = 0.021
            if i == 3 and row == 5:
                w += 0.0246 * 6
                x += 0.0246 * 3
            y = row * 0.024 - 0.099
            g.box(soft, x, y, 0.024, w, 0.021, 0.004)
            g.box(trim, x + 0.004, y - 0.004, 0.0262, 0.003, 0.002, 0.0005)
    attach(g, trainer, 'Trainer   /   laptop keyboard and glass trackpad', 47.105, 100.753, 0.806, r=0.0006)
    g = Mesh()
    g.box(screen, 0, 0, 0.136, 0.435, 0.013, 0.274)
    g.box(soft, 0, 0.007, 0.14, 0.426, 0.002, 0.259)
    g.box(indigo, 0, 0.0082, 0.14, 0.409, 0.001, 0.237)
    # A muted display of interval splits.
    g.box(grille, 0, 0.009, 0.123, 0.39, 0.0008, 0.187)
    for i in range(20):
        height = 0.022 + 0.048 * i / 19 + 0.011 * cos(i * 1.949)
        g.box(marks[0 if i % 3 else 1], 0.167 - 0.016 * i, 0.01, 0.063 + height * 0.5, 0.011, 0.001, height)
    for i in range(4):
        g.box(marks[(i + 1) % 6], 0.144 - 0.095 * i, 0.01, 0.183, 0.078, 0.001, 0.027)
    for i in range(4):
        x = 0.144 - 0.095 * i
        for j in range(3):
            g.box(trim, x + 0.009 - 0.006 * j, 0.0109, 0.19 - 0.006 * j, 0.043 - 0.008 * j, 0.0004, 0.002)
    for i in range(5):
        g.box(wire_blue, 0, 0.0096, 0.06 + 0.023 * i, 0.376, 0.0002, 0.001)
    g.box(trim, 0.124, 0.01, 0.236, 0.131, 0.0007, 0.009)
    g.box(chrome, -0.138, 0.01, 0.236, 0.076, 0.0007, 0.006)
    g.ell(pen, 0, 0.007, 0.266, 0.003, 0.002, 0.003, 7)
    g.arch(chrome, 0, -0.007, 0.139, 0.017, 0.019, 0.004, 0.0013, 20, 0.809 * pi, 2.191 * pi)
    lid = attach(g, trainer, 'Trainer   /   hinged display', 47.105, 100.614, 0.833, r=0.0004)
    lid.rotation_euler.x = 0.248


def trainers_desk():
    g = Mesh()
    g.box(maple, 0, 0, 0.78, 2.18, 0.819, 0.051)
    g.box(oak, 0, 0, 0.744, 2.141, 0.779, 0.024)
    g.box(figured, 0, -0.25, 0.408, 2.043, 0.041, 0.576)
    g.box(walnut, 0, -0.276, 0.405, 1.907, 0.026, 0.453)
    g.box(oak, 0, 0, 0.707, 2.078, 0.686, 0.063)
    for s in (-1, 1):
        for t in (-1, 1):
            x, y = s * 1.003, t * 0.285
            g.box(oak, x, y, 0.413, 0.092, 0.106, 0.66)
            g.frustum(stile, x, y, PARQUET, 0.116, 0.064, 0.073, 0.09, 0.095)
            g.box(bronze, x, y, 0.089, 0.094, 0.105, 0.016)
        g.box(stile, 1.003 * s, 0, 0.399, 0.071, 0.541, 0.549)
        g.box(oak, 0, -0.294, 0.406 + 0.234 * s, 1.953, 0.024, 0.033)
        g.box(oak, 0.948 * s, -0.294, 0.406, 0.033, 0.024, 0.473)
        g.box(carve, 0, -0.308, 0.406 + 0.214 * s, 1.867, 0.011, 0.006)
        g.box(carve, 0.927 * s, -0.308, 0.406, 0.006, 0.011, 0.432)
    for x in (-0.615, 0, 0.615):
        g.box(maple, x, 0.317, 0.647, 0.604, 0.075, 0.12)
        g.box(oak, x, 0.359, 0.647, 0.57, 0.024, 0.09)
        g.box(ink, x, 0.377, 0.651, 0.13, 0.031, 0.021)
    attach(g, trainer, 'Trainer   /   maple desk and inset panel', 47.841, 100.73, r=0.0045)
    g = Mesh()
    for s in (-1, 1):
        for t in (-1, 1):
            caster(g, s * 0.209, t * 0.203, 0.085)
    g.box(ink, 0, 0, 0.349, 0.513, 0.593, 0.522)
    g.box(steel, 0, 0, 0.623, 0.551, 0.617, 0.034)
    for z, h in [(0.188, 0.196), (0.368, 0.14), (0.52, 0.14)]:
        g.box(grille, 0, -0.299, z, 0.483, 0.023, h)
        g.box(soft, 0, -0.315, z + h * 0.252, 0.189, 0.014, 0.044)
        g.box(chrome, 0, -0.326, z + h * 0.31, 0.192, 0.022, 0.016)
        g.box(steel, 0.121, -0.317, z - 0.038, 0.106, 0.012, 0.034)
        g.box(paper, 0.121, -0.325, z - 0.038, 0.088, 0.002, 0.022)
    g.rod(chrome, (-0.201, -0.302, 0.549), (-0.201, -0.32, 0.549), 0.02, 12)
    g.box(soft, -0.201, -0.322, 0.549, 0.005, 0.004, 0.018)
    for j in range(5):
        g.box(screen, 0.257, -0.154, 0.478 + j * 0.019, 0.006, 0.129, 0.009)
    attach(g, trainer, 'Trainer   /   lockable roller pedestal', 49.242, 100.788, r=0.003)
    g = Mesh()
    # A mouse mat on the trainer's right with a wheel and a split palm shell.
    g.box(hide, -0.391, 0.18, 0.807, 0.169, 0.211, 0.003, -0.084)
    g.ell(screen, -0.393, 0.17, 0.817, 0.034, 0.056, 0.016, 12)
    g.ell(ink, -0.393, 0.173, 0.827, 0.033, 0.051, 0.013, 12)
    g.rod(soft, (-0.397, 0.139, 0.836), (-0.39, 0.139, 0.836), 0.009, 12)
    g.box(soft, -0.393, 0.138, 0.837, 0.0018, 0.032, 0.002)
    # Spring-balanced task light on paired articulated arms.
    g.turn(chrome, 0.79, -0.115, [(0.806, 0.124), (0.821, 0.121), (0.828, 0.091), (0.833, 0.027), (0.887, 0.024)])
    g.turn(ink, 0.79, -0.115, [(0.824, 0.065), (0.829, 0.064)])
    joints = [(0.79, 0.867), (0.894, 1.169), (0.526, 1.378)]
    for x, z in joints:
        g.rod(ink, (x, -0.146, z), (x, -0.085, z), 0.026, 12)
        g.rod(chrome, (x, -0.151, z), (x, -0.08, z), 0.014, 10)
    for a, b in pairwise(joints):
        for offset in (-0.024, 0.024):
            g.rod(chrome, (a[0], -0.115 + offset, a[1]), (b[0], -0.115 + offset, b[1]), 0.011)
    piping(
        g,
        ink,
        [
            (
                0.811 + 0.047 * j / 65 + 0.009 * cos(j * 1.55),
                -0.111 + 0.009 * sin(j * 1.55),
                0.936 + 0.152 * j / 65,
            )
            for j in range(66)
        ],
        0.002,
    )
    g.box(ink, 0.466, -0.115, 1.372, 0.411, 0.109, 0.037)
    g.box(lit, 0.466, -0.115, 1.35, 0.393, 0.089, 0.015)
    g.box(chrome, 0.466, -0.115, 1.391, 0.403, 0.103, 0.008)
    for j in range(9):
        g.box(ink, 0.398 + j * 0.018, -0.115, 1.395, 0.007, 0.057, 0.002)
    for s in (-1, 1):
        g.turn(steel, 0.927 * s, -0.267, [(0.805, 0.035), (0.809, 0.035)])
        g.turn(soft, 0.927 * s, -0.267, [(0.809, 0.029), (0.81, 0.029)])
    stationery(g, 0.372, 0.169, 0.806, with_pen=False)
    clipboard = Mesh()
    report(clipboard, 0, 0, 0)
    attach(clipboard, trainer, 'Trainer   /   interval chart', 47.837, 100.894, 0.819, turn=pi - 0.116, r=0.0004)
    g.rod(pen, (0.165, 0.246, 0.813), (0.198, 0.074, 0.813), 0.007)
    g.rod(gold, (0.198, 0.074, 0.813), (0.2, 0.061, 0.813), 0.007, 10, 0.001)
    mug(g, -0.395, -0.082, 0.806)
    attach(g, trainer, 'Trainer   /   lamp with spring and articulated joints', 47.841, 100.73, r=0.001)
    lamp('Desk light', trainer, (48.307, 100.615, 1.422), 5.0, 14.0, (1, 0.88, 0.725), 0.143)
    laptop()
    swivel()
