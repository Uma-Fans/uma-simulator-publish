"""Student council suite, textiles, seating and display cabinet."""

from itertools import pairwise
from math import cos, pi, sin, tau
from random import Random

from craft import Mesh, bronze, gold, iron, ivory, lime, oak, sill, teak, trim
from east_return.fittings import (
    attach,
    baize,
    binding,
    carve,
    coral,
    cord,
    council,
    curtains,
    figured,
    frame,
    glazed,
    glow,
    hide,
    indigo,
    leaf,
    marks,
    orchid,
    pad,
    piping,
    point,
    potted,
    rng,
    rose,
    silk,
    stile,
)
from mathutils import Vector
from teaching.rooms import blonde, lit, paper, text


def council_shell():
    g = Mesh()
    # Pocket reception across the north side preserves the hallway connection.
    for a, b in [(-3.916, -3.34), (-1.827, 4.0)]:
        g.slab(lime, 3.861, 3.984, a, b, 0, 4.123)
        g.slab(carve, 3.798, 3.866, a, b, 0, 1.149)
        for z in (0.09, 1.18, 3.92):
            g.slab(frame, 3.728, 3.866, a, b, z - 0.052, z + 0.052)
    for y in (-3.35, -1.831):
        g.box(carve, 3.918, y, 1.273, 0.181, 0.102, 2.557)
    g.slab(lime, 3.861, 3.984, -3.34, -1.828, 2.533, 4.119)
    g.box(frame, 3.912, -2.579, 2.581, 0.192, 1.758, 0.133)
    for i in range(40):
        g.box(carve, -2.523 + i * 0.159, 3.946, 0.554, 0.154, 0.091, 1.102)
    for a, b in [(-2.61, -2.165), (-0.911, -0.634), (0.634, 0.91), (2.164, 3.95)]:
        g.slab(lime, a, b, 3.92, 4.037, 1.04, 4.12)
    for z, h in [(0.105, 0.171), (1.089, 0.123), (1.199, 0.045), (3.921, 0.127), (4.026, 0.092)]:
        g.box(frame, 0.676, 3.858, z, 6.53, 0.129, h)
    for x in (-2.471, 3.454):
        for z, h in [(2.071, 1.284), (3.233, 0.466)]:
            w = 0.346 if x < 0 else 0.718
            for s in (-1, 1):
                g.box(carve, x + s * w / 2, 3.842, z, 0.038, 0.058, h)
                g.box(carve, x, 3.842, z + s * h / 2, w + 0.037, 0.058, 0.038)
    g.box(frame, 0.631, 0, 4.065, 6.61, 7.893, 0.063)
    g.box(ivory, 0.631, 0, 4.007, 6.34, 7.61, 0.089)
    for x in (-1.45, 1.45):
        for y in (-1.862, 0.0, 1.862):
            g.box(sill, x, y, 3.951, 0.317, 1.382, 0.048)
            g.box(lit, x, y, 3.924, 0.264, 1.343, 0.029)
        glow(council, x, -0.448, 3.76, 140, 2.09)
    g.turn(gold, 0, 0, [(3.892, 0.196), (3.963, 0.212)])
    g.turn(lit, 0, 0, [(3.88, 0.16), (3.91, 0.161)])
    attach(g, council, 'Council   /   panelled vestibule, lights and coffers', r=0.006)
    g = Mesh()
    for i in range(50):
        for j in range(4):
            g.box(
                rng.choice([blonde, oak, blonde]),
                -2.468 + i * 0.2066,
                (j - 1.5) * 1.98,
                0.005,
                0.205,
                1.978,
                0.021,
            )
    attach(g, council, 'Council   /   maple strip floor', r=0)
    curtains(council, 0, 3.854, 2.13, 0.513, 3.815, rose, 0)
    curtains(council, -2.519, 1.39, 2.11, 0.558, 3.73, rose, pi / 2)
    g = Mesh()
    for center_x, stand, r, drop in [
        (-1.323, 3.491, 1.02, 0.58),
        (1.323, 3.491, 1.02, 0.58),
        (0, 3.359, 1.287, 0.751),
    ]:
        verts = []
        for i in range(49):
            a = pi * i / 48
            for j in range(33):
                u = j / 32
                verts.append(
                    (
                        center_x + r * cos(a),
                        stand - 0.057 * sin(8 * pi * u) - 0.047 * sin(a),
                        3.827 - u * drop * sin(a),
                    )
                )
        g.add(
            rose,
            verts,
            [(j + i * 33, j + 1 + i * 33, j + 34 + i * 33, j + 33 + i * 33) for i in range(48) for j in range(32)],
            True,
        )
        for i in range(48):
            g.rod(binding, verts[32 + i * 33], verts[32 + (i + 1) * 33], 0.037, 7)
    for s in (-1, 1):
        for j in range(9):
            x = 2.178 * s
            g.rod(
                binding,
                (x - 0.096 * (-1) ** j, 3.545, 3.758 - 0.296 * j),
                (x + 0.096 * (-1) ** j, 3.545, 3.462 - 0.296 * j),
                0.032,
                7,
            )
    attach(g, council, 'Council   /   festoon valances and fringe', r=0)
    potted(council, 1.952, 2.832, 1.872)


def carpet(x, y, w, d, base, pattern):
    g = Mesh()
    g.box(base, 0, 0, 0.021, w, d, 0.023)
    for j, (inset, line) in enumerate([(0.051, 0.009), (0.094, 0.041), (0.167, 0.011), (0.24, 0.013)]):
        for sign in (-1, 1):
            g.box(pattern, sign * (w / 2 - inset), 0, 0.034, line, d - 2 * inset, 0.004)
            g.box(pattern, 0, sign * (d / 2 - inset), 0.034, w - 2 * inset, line, 0.004)

    def medallion(cx, cy, r, petals):
        for layer, scale, material in [(0, 1.0, pattern), (1, 0.864, base), (2, 0.71, pattern)]:
            outline = []
            for j in range(120):
                t = j * tau / 120
                reach = r * scale * (1 + 0.164 * sin(t * petals))
                outline.append((cx + reach * cos(t), cy + reach * sin(t), 0.035 + 0.0007 * layer))
            g.add(material, outline, [tuple(range(120))])
        for j in range(petals):
            a = j * tau / petals
            g.box(
                base,
                cx + r * 0.398 * cos(a),
                cy + r * 0.398 * sin(a),
                0.0377,
                0.225 * r,
                0.159 * r,
                0.001,
                a + pi / 4,
            )

    medallion(0, 0, min(w, d) * 0.195, 12)
    for s in (-1, 1):
        for t in (-1, 1):
            medallion(s * (w * 0.5 - 0.443), t * (d * 0.5 - 0.443), 0.146, 8)
        for a, span in [(0, w), (1, d)]:
            count = round((span - 0.49) / 0.112)
            for i in range(count):
                place = (i - (count - 1) * 0.5) * 0.112
                x0, y0 = (s * (w / 2 - 0.173), place) if a else (place, s * (d / 2 - 0.173))
                g.box(pattern, x0, y0, 0.037, 0.068, 0.071, 0.003, pi / 4)
                g.box(base, x0, y0, 0.039, 0.031, 0.031, 0.001, pi / 4)
    for j in range(40):
        t = tau * j / 40
        x0 = 0.821 * cos(t)
        y0 = 0.577 * sin(t)
        g.box(pattern, x0, y0, 0.0365, 0.125, 0.052, 0.0027, t + 0.674)
        g.box(pattern, x0 + 0.042 * cos(t), y0 + 0.042 * sin(t), 0.0379, 0.091, 0.037, 0.001, t - 0.674)

    attach(g, council, 'Council   /   woven border rug', x, y, r=0)


def bouquet(x, y, z):
    g = Mesh()
    g.turn(
        trim,
        0,
        0,
        [
            (0, 0.048),
            (0.008, 0.057),
            (0.017, 0.054),
            (0.041, 0.086),
            (0.079, 0.099),
            (0.11, 0.092),
            (0.143, 0.059),
            (0.158, 0.055),
            (0.169, 0.064),
            (0.173, 0.061),
            (0.17, 0.055),
        ],
    )
    g.turn(gold, 0, 0, [(0.162, 0.06), (0.167, 0.064)])
    for j in range(16):
        a = tau * j / 16
        piping(
            g,
            trim,
            [
                (r * cos(a), r * sin(a), h)
                for h, r in [(0.027, 0.064), (0.041, 0.086), (0.079, 0.099), (0.11, 0.092), (0.143, 0.059)]
            ],
            0.004,
        )
    floral = Random(712)
    for i in range(12):
        a = 2.4 * i
        r = 0.042 + 0.129 * i / 12
        end = (r * cos(a), r * sin(a), 0.346 - 0.13 * i / 12)
        origin = (r * 0.214 * cos(a), r * 0.214 * sin(a), 0.163)
        g.rod(leaf[0], origin, end, 0.003, 6)
        for j in range(2):
            o = Vector(origin).lerp(Vector(end), 0.39 + j * 0.21)
            t = a + 0.91 * (-1) ** j
            for side in (-1, 1):
                across = Vector((-sin(t), cos(t), 0)) * side
                along = Vector((cos(t), sin(t), 0.34))
                g.add(
                    leaf[(i + j) % 4],
                    [
                        o,
                        o + 0.056 * along + 0.027 * across,
                        o + 0.112 * along,
                        o + 0.057 * along + Vector((0, 0, 0.014)),
                    ],
                    [(0, 1, 3), (1, 2, 3)],
                    True,
                )
        center = Vector(end)
        normal = Vector((0.825 * cos(a), 0.825 * sin(a), 0.93)).normalized()
        cross = normal.orthogonal().normalized()
        up = normal.cross(cross)
        for j in range(11):
            b = tau * j / 11 + floral.random() * 0.16
            along = cos(b) * cross + sin(b) * up
            across = sin(b) * cross - cos(b) * up
            petals = []
            for k in range(5):
                t = k * 0.25
                for side in (-1, 0, 1):
                    petals.append(
                        center
                        + along * (0.007 + 0.043 * t - 0.005 * t * abs(side))
                        + across * side * (0.004 + 0.01 * sin(t * pi * 0.762))
                        + normal * (0.014 * t * t + 0.0027 * abs(side))
                    )
            g.add(
                (trim, marks[1], coral, rose)[i % 4],
                petals,
                [(m, m + 3, m + 4, m + 1) for m in range(12) if m % 3 != 2],
                True,
            )
        g.ell(binding, *end, 0.014, 0.014, 0.013, 7)
    attach(g, council, 'Council   /   porcelain and flowers', x, y, z, r=0)


def couch(side):
    # Facing along local +X. The seat and its rolled ends follow the settee section.
    def place(g, name, r=0):
        return attach(
            g, council, 'Council   /   ' + name, 1.36 * side, -0.42, 0.036, turn=pi if side == 1 else 0, r=r
        )

    g = Mesh()
    for s in (-1, 1):
        for t in (-1, 1):
            g.turn(
                stile,
                t * 0.377,
                s * 0.881,
                [(0, 0.039), (0.022, 0.047), (0.057, 0.039), (0.088, 0.062), (0.122, 0.063)],
            )
        g.box(figured, 0, s * 0.922, 0.16, 0.93, 0.107, 0.139)
    g.box(frame, 0, 0, 0.121, 0.954, 1.947, 0.057)
    g.box(baize, 0, 0, 0.266, 0.976, 1.995, 0.264)
    g.box(baize, -0.381, 0, 0.716, 0.201, 1.965, 0.783)
    place(g, 'Bun feet and velvet rails', 0.037).modifiers[0].segments = 4
    g = Mesh()
    piping(g, silk, [(0.488, -0.912, 0.19), (0.488, 0.912, 0.19)], 0.007)
    for s in (-1, 1):
        pad(g, baize, (0.101, s * 0.412, 0.447), (0.804, 0.816, 0.148), cord)
        for z, r in [(0.339, 0.179), (0.60, 0.127)]:
            y = s * 0.986
            g.rod(baize, (-0.48, y, z), (0.485, y, z), r, 36)
            for dx in (-0.416, 0.433):
                piping(
                    g, cord, [(dx, y + r * cos(tau * i / 40), z + r * sin(tau * i / 40)) for i in range(41)], 0.004
                )
            for m, x, rad in [(frame, 0.489, r), (bronze, 0.492, r - 0.013), (stile, 0.495, r - 0.024)]:
                g.rod(m, (x - 0.009, y, z), (x, y, z), rad, 36)
            if z > 0.5:
                g.ell(bronze, 0.495, y, z, 0.012, 0.039, 0.039, 12)
                g.ell(figured, 0.503, y, z, 0.008, 0.024, 0.024, 10)
        for i in range(14):
            a = tau * i / 14
            g.ell(bronze, 0.496, s * 0.986 + 0.143 * cos(a), 0.339 + 0.143 * sin(a), 0.006, 0.006, 0.006, 6)
    # Model the actual folds and tufts. Each diagonal runs into a recessed button.
    pts = []
    cols = 97
    for j in range(49):
        v = j / 48
        for i in range(cols):
            u = i / 96
            y = (u - 0.5) * 1.822
            z = 0.453 + 0.623 * v
            a, b = (u - 0.5) * 6, (v - 0.5) * 3
            diamonds = (abs(sin(pi * (a + b)) * sin(pi * (a - b)))) ** 0.38
            x = -0.211 - 0.061 * v + 0.076 * diamonds
            pts.append((x, y, z))
            if (i - 48) % 8 == 0 and j % 8 == 0 and (i + j) % 16 == 8 and 0 < i < 96 and 0 < j < 48:
                g.ell(silk, x + 0.01, y, z, 0.023, 0.024, 0.024, 8)
                g.ell(rose, x + 0.024, y, z, 0.016, 0.016, 0.016, 8)
    g.add(baize, pts, [(j, j + 1, j + 1 + cols, j + cols) for j in range(cols * 48) if j % cols < 96], True)
    for i in (0, 96):
        edge = pts[i::cols]
        piping(g, cord, edge, 0.005)
        for a, b in pairwise(edge):
            g.add(baize, [a, b, (-0.39, b[1], b[2]), (-0.39, a[1], a[2])], [(0, 1, 2, 3)])
    for i in range(96):
        a, b = pts[-cols + i], pts[-cols + i + 1]
        g.add(baize, [a, b, (-0.383, b[1], 1.108), (-0.383, a[1], 1.108)], [(0, 1, 2, 3)])
    piping(g, cord, [(-0.362, -0.908, 1.107), (-0.362, 0.908, 1.107)], 0.005)
    place(g, 'Pinched diamond tufting and rolled arm rests')
    for i in range(2 if side == 1 else 1):
        g = Mesh()
        size = 0.576 - i * 0.161
        pad(
            g,
            orchid if i == 0 else coral,
            (0, 0, 0),
            (size, size, 0.261 - i * 0.057),
            trim if i == 0 else binding,
            True,
            True,
        )
        cushion = attach(
            g,
            council,
            'Council   /   piped satin pillow',
            1.343 * side - 0.189 * i,
            0.057 - 0.173 * i,
            0.785 - 0.057 * i,
            turn=0.115 * side,
            r=0,
        )
        cushion.rotation_euler.y = 0.358 * side
        cushion.rotation_euler.x = 0.211


def cabinet():
    # Glazed upper cabinet. The shallow shelves contain the council's bound volumes.
    g = Mesh()
    g.box(stile, 3.706, 2.739, 1.42, 0.073, 1.657, 2.811)
    for s in (-1, 1):
        g.box(stile, 3.378, 2.739 + s * 0.792, 1.423, 0.693, 0.077, 2.816)
        y = 2.739 + s * 0.391
        g.box(stile, 3.007, y, 0.251, 0.109, 0.776, 0.469)
        g.box(glazed, 3.001, y, 1.611, 0.011, 0.719, 2.238)
        for t in (-1, 1):
            g.box(stile, 3.001, y + 0.351 * t, 1.61, 0.077, 0.062, 2.369)
            g.box(figured, 3.001, y, 1.61 + 1.132 * t, 0.077, 0.73, 0.099)
        piping(
            g,
            bronze,
            [
                (2.969, 2.739 + s * 0.094, 1.019),
                (2.925, 2.739 + s * 0.094, 1.032),
                (2.925, 2.739 + s * 0.094, 1.205),
                (2.969, 2.739 + s * 0.094, 1.218),
            ],
            0.012,
            9,
        )
    for j in range(6):
        z = 0.485 + j * 0.443
        g.box(figured, 3.388, 2.739, z, 0.621, 1.521, 0.037)
        if j < 5:
            for k in range(15):
                y = 2.739 + (k - 7) * 0.095
                color = [frame, hide, indigo, teak, stile][(k // 3 + j) % 5]
                height = 0.274 + 0.068 * cos(1.55 * k + j) ** 2
                g.box(color, 3.313, y, z + 0.019 + height * 0.5, 0.347, 0.089, height)
                g.box(bronze, 3.138, y, z + 0.094, 0.007, 0.081, 0.007)
                g.box(bronze, 3.138, y, z + height - 0.05, 0.007, 0.081, 0.011)
    g.box(figured, 3.352, 2.739, 2.811, 0.855, 1.725, 0.091)
    g.box(frame, 3.352, 2.739, 2.883, 0.908, 1.792, 0.057)
    attach(g, council, 'Council   /   glass-fronted bookcase', x=-0.025, y=0.061, r=0.003)
    g = Mesh()
    g.box(stile, 3.369, 0.127, 0.554, 0.79, 3.536, 1.033)
    for m, z, h, w, d in [
        (frame, 0.094, 0.111, 0.847, 3.57),
        (carve, 0.136, 0.028, 0.866, 3.596),
        (bronze, 1.055, 0.011, 0.836, 3.561),
        (figured, 1.088, 0.052, 0.849, 3.61),
        (frame, 1.138, 0.046, 0.892, 3.659),
    ]:
        g.box(m, 3.346, 0.127, z, w, d, h)
    for i in range(5):
        y = 0.127 + (i - 2) * 0.686
        for j in range(3):
            z = 0.283 + j * 0.253
            g.box(frame, 2.96, y, z, 0.038, 0.66, 0.242)
            g.box(stile, 2.937, y, z, 0.024, 0.602, 0.186)
            g.box(carve, 2.92, y, z, 0.017, 0.571, 0.156)
            for s in (-1, 1):
                g.rod(gold, (2.918, y + s * 0.075, z + 0.026), (2.884, y + s * 0.075, z + 0.026), 0.022, 12)
            piping(
                g,
                bronze,
                [
                    (
                        2.884 - 0.038 * sin(t * pi / 14),
                        y + 0.075 * cos(t * pi / 14),
                        z + 0.026 - 0.065 * sin(t * pi / 14),
                    )
                    for t in range(15)
                ],
                0.0085,
                9,
            )
        g.box(stile, 2.952, y, 0.98, 0.061, 0.666, 0.114)
        for j in range(5):
            for s in (-1, 1):
                curve = []
                for k in range(13):
                    t = k * pi / 6
                    curve.append((2.917, y + (j - 2) * 0.129 + 0.054 * cos(t), 0.98 + s * 0.034 * sin(2 * t)))
                piping(g, carve, curve, 0.006)
    g.box(binding, 3.744, 0.311, 2.398, 0.096, 2.41, 1.011)
    g.box(orchid, 3.68, 0.311, 2.398, 0.052, 2.254, 0.879)
    g.box(paper, 3.639, 0.311, 2.398, 0.049, 2.087, 0.735)
    for s in (-1, 1):
        for m, h, w in [(bronze, 0.467, 0.029), (gold, 0.436, 0.012), (gold, 0.364, 0.009)]:
            g.box(m, 3.608, 0.311, 2.398 + s * h, 0.023, 2 * h + 1.35, w)
            g.box(m, 3.608, 0.311 + s * (h + 0.675), 2.398, 0.023, w, 2 * h + w)
    attach(g, council, 'Council   /   cherrywood credenza and gilt frame', r=0.005)
    text(council, 'Eclipse first,\nthe rest nowhere.', point(council, 3.607, 0.311, 2.387), 0, 0.207, frame)
    g = Mesh()
    for z, w, d, h, m in [
        (0.019, 0.286, 0.714, 0.038, frame),
        (0.047, 0.262, 0.665, 0.027, bronze),
        (0.081, 0.245, 0.653, 0.062, stile),
    ]:
        g.box(m, 0, 0, z, w, d, h)
    g.box(stile, 0, 0, 0.162, 0.207, 0.432, 0.148)
    for s in (-1, 1):
        g.ell(carve, 0, s * 0.213, 0.121, 0.107, 0.084, 0.086, 12)
        piping(
            g,
            bronze,
            [(-0.115, s * (0.194 + 0.086 * t / 13), 0.208 - 0.094 * sin(pi * t / 27)) for t in range(14)],
            0.008,
            9,
        )
    g.rod(figured, (-0.109, 0, 0.245), (0.101, 0, 0.245), 0.219, 48)
    g.rod(bronze, (-0.123, 0, 0.245), (-0.106, 0, 0.245), 0.196, 48)
    g.rod(stile, (-0.132, 0, 0.245), (-0.122, 0, 0.245), 0.173, 48)
    g.rod(paper, (-0.136, 0, 0.245), (-0.131, 0, 0.245), 0.147, 48)
    for i in range(60):
        a = tau * i / 60
        r = 0.107 if i % 5 == 0 else 0.127
        g.rod(
            frame,
            (-0.14, r * cos(a), 0.245 + r * sin(a)),
            (-0.14, 0.138 * cos(a), 0.245 + 0.138 * sin(a)),
            0.0055 if i % 5 == 0 else 0.002,
            6,
        )
    for a, length in [(1.17, 0.123), (2.67, 0.089)]:
        g.rod(iron, (-0.143, 0, 0.245), (-0.143, length * cos(a), 0.245 + length * sin(a)), 0.009, 7, 0.003)
    g.ell(bronze, -0.147, 0, 0.245, 0.007, 0.011, 0.011, 8)
    attach(g, council, 'Council   /   mantel clock', 3.266, 0.021, 1.162, r=0.002)
    bouquet(3.237, 1.091, 1.163)
