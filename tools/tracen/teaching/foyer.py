"""Visitor desk, entrance storage, landing joinery and the service side of the main stairs.

The desk faces the open doors from the east side, with the two gallery
approaches, both reading-room approaches and the stair axis left free.
"""

from math import cos, hypot, pi, sin, tau
from random import Random

from craft import collection, gold, iron, ivory, lime, mat, sage, teak, trim
from grounds.wayfinding import map_panel
from joinery import arc_rect, brass, chair, ink, paper, veneer, walnut
from teaching.atelier import (
    Detail,
    Site,
    biscuit,
    bright,
    cabinet,
    close,
    honey,
    navy,
    pearl,
    pecan,
    planter,
    spruce,
    vellum,
    zinc,
)
from teaching.classwork import book
from teaching.rooms import upper
from teaching.school import floor, insignia, step

hall = collection("Visitor hall   /   entrance and landings", upper)
desk = Site(hall, "Reception   /   counter and campus directory", (3.02, 116.415, floor), -pi / 2)
lobby = Site(hall, "Vestibule   /   visitors and shoe lockers", (0, 0, floor))
stairs = Site(hall, "Landings   /   dado, plasterwork and directions")
r = Random(626)
bay = veneer("Visitor hall • quarter-sawn bay", 0, ("422419", "7b4226", "c58f61"), 0.29)
upright = veneer("Visitor hall • turned posts", 2, ("472618", "7d4125", "bd7a4b"), 0.33)
quilt = mat("Visitor hall • padded brocade", "29574e", 0.61, grain=161, other="488067", bump=0.00045)
felt = mat("Visitor hall • felt", "2c6156", 0.72, grain=166, other="4f8976", bump=0.00033)
ebonite = mat("Visitor hall • black Bakelite", "24232b", 0.25)
jade = mat("Visitor hall • jade shade", "0d5e36", 0.21, grain=4, other="209346", bump=0.00008)
oxblood = mat("Visitor hall • book cloth", "762f28", 0.48, grain=210, other="a75647", bump=0.00027)
flax = mat("Visitor hall • undyed felt", "c69f70", 0.82, grain=124, other="e9d2aa", bump=0.00059)
rib = mat("Visitor hall • nonslip sole", "473d3a", 0.77)
navy_cotton = mat("Visitor hall • navy cotton", "24445b", 0.68, grain=106, other="39657c", bump=0.00019)
peach = mat("Visitor hall • peach cotton", "bc7160", 0.72, grain=106, other="ef9a88", bump=0.00021)


def counter():
    g = Detail()
    # A full-width knee space and two banks of drawers behind a bowed timber front.
    g.rounded(pecan, 0, -0.301, 0.441, 2.703, 0.139, 0.879, 0.037)
    g.rounded(pecan, 0, -0.312, 0.066, 2.778, 0.187, 0.132, 0.043, 0.009)
    g.rounded(honey, 0, -0.32, 0.123, 2.824, 0.185, 0.052, 0.043, 0.008)
    g.rounded(brass, 0, -0.321, 0.156, 2.787, 0.178, 0.021, 0.042, 0.004)
    for s in (-1, 1):
        x = s * 0.996
        g.rounded(pecan, x, 0.087, 0.068, 0.61, 0.682, 0.135, 0.028)
        g.rounded(bay, x, 0.086, 0.481, 0.685, 0.764, 0.772, 0.034)
        for i in range(3):
            h = 0.244 + i * 0.241
            g.face(walnut, x, 0.469, h, 0.632, 0.229, 0.04, 0.015)
            g.face(bay, x, 0.489, h, 0.56, 0.164, 0.018, 0.014)
            for j in (-1, 1):
                g.rod(gold, (x + j * 0.089, 0.493, h), (x + j * 0.089, 0.531, h), 0.012, 12)
            g.rod(brass, (x - 0.103, 0.53, h), (x + 0.103, 0.53, h), 0.009, 12)
            g.rod(brass, (x, 0.493, h + 0.046), (x, 0.506, h + 0.046), 0.018, 12)
            g.rod(ink, (x, 0.505, h + 0.046), (x, 0.508, h + 0.046), 0.005, 9, flat_caps=True)
        for j in range(2):
            sx = s * (0.572 + j * 0.724)
            g.turn(
                upright,
                sx,
                -0.386,
                [
                    (0.153, 0.071),
                    (0.183, 0.074),
                    (0.19, 0.069),
                    (0.204, 0.064),
                    (0.234, 0.071),
                    (0.258, 0.054),
                    (0.666, 0.055),
                    (0.683, 0.068),
                    (0.709, 0.072),
                    (0.74, 0.061),
                    (0.769, 0.075),
                    (0.821, 0.076),
                ],
                20,
            )
            for h in (0.192, 0.738):
                g.turn(brass, sx, -0.386, [(h - 0.006, 0.072), (h + 0.006, 0.072)])
            for k in range(7):
                t = pi * (k + 0.5) / 7
                g.rod(
                    honey,
                    (sx + 0.053 * cos(t), -0.386 - 0.053 * sin(t), 0.269),
                    (sx + 0.053 * cos(t), -0.386 - 0.053 * sin(t), 0.653),
                    0.0049,
                    6,
                )
        for y in (-0.167, 0.292):
            g.box(honey, s * 1.337, y, 0.448, 0.024, 0.037, 0.623)
        g.panel(pecan, s * 1.337, 0.04, 0.45, 0.42, 0.629, 0.02, 0.018)
        g.panel(bay, s * 1.352, 0.04, 0.45, 0.357, 0.543, 0.013, 0.016)
    for x, w in ((-0.935, 0.552), (0, 0.961), (0.935, 0.552)):
        g.face(honey, x, -0.381, 0.469, w, 0.553, 0.037, 0.013)
        g.face(pecan, x, -0.404, 0.469, w - 0.04, 0.49, 0.02, 0.017)
        g.face(bay, x, -0.416, 0.469, w - 0.089, 0.443, 0.014, 0.023)
        # A narrow gilded wire follows the rounded edge of the recessed field.
        outline = [(x + u, -0.423, 0.469 + v) for u, v in arc_rect(w - 0.121, 0.411, 0.029, 4)]
        g.pipe(brass, outline + [outline[0]], 0.003, 6)
    for x in (-0.927, 0.927):
        k = len(g.v)
        insignia(g, -0.445, 0.473, 0.193)
        g.transform(k, lambda u, v, w, x=x: (x + u, v, w))
    g.face(brass, 0, -0.43, 0.474, 0.766, 0.347, 0.017, 0.027)
    g.face(spruce, 0, -0.441, 0.474, 0.744, 0.325, 0.01, 0.026)
    g.sign(ivory, "受　付", 0, -0.45, 0.531, 0.352, 0.122)
    g.sign(vellum, "R E C E P T I O N", 0, -0.45, 0.391, 0.519, 0.048)
    for s in (-1, 1):
        for h in (0.349, 0.597):
            g.rod(brass, (s * 0.334, -0.443, h), (s * 0.334, -0.452, h), 0.009)
    for m, z, w, d, h in (
        (pecan, 0.799, 2.769, 0.881, 0.087),
        (walnut, 0.846, 2.818, 0.942, 0.034),
        (brass, 0.867, 2.844, 0.95, 0.013),
        (bay, 0.899, 2.873, 0.982, 0.059),
    ):
        g.rounded(m, 0, 0, z, w, d, h, 0.095, 0.009)
    # The blotter is slightly recessed from the rim.
    g.rounded(pecan, 0, -0.086, 0.932, 1.051, 0.64, 0.008, 0.037, 0.0013)
    g.rounded(felt, 0, -0.086, 0.937, 1.021, 0.61, 0.005, 0.027, 0.001)
    # The old straight rule crossed the bell foot. Run the wire round the
    # leather, with a brass corner stud outside each of the curved returns.
    trim_line = [(u, v - 0.086, 0.9396) for u, v in arc_rect(0.988, 0.576, 0.026, 5)]
    g.pipe(brass, trim_line + [trim_line[0]], 0.0012, 6)
    for x in (-0.482, 0.482):
        for y in (-0.36, 0.188):
            g.turn(brass, x, y, [(0.9393, 0.005), (0.9404, 0.005), (0.941, 0.003)], 12, flat_caps=True)
    g.turn(felt, 0.384, -0.207, [(0.9394, 0.084), (0.94, 0.084)], 40, flat_caps=True)
    return g


def register():
    g = Detail()
    # A linen-bound open register with gently curved leaves at the gutter.
    g.rounded(oxblood, 0, 0, 0.006, 0.513, 0.322, 0.012, 0.009, 0.002)
    for s in (-1, 1):
        x = s * 0.122
        g.rounded(paper, x, 0, 0.018, 0.236, 0.307, 0.016, 0.005, 0.002)
        for j in range(5):
            g.box(flax, x, -0.1535, 0.013 + 0.0026 * j, 0.221, 0.0007, 0.0005)
        g.box(oxblood, x, 0.115, 0.0266, 0.192, 0.002, 0.0008)
        for j in range(12):
            g.box(spruce, x, -0.122 + 0.0195 * j, 0.0265, 0.191, 0.0007, 0.0011)
        for dx in (-0.095, -0.052, 0.003, 0.059, 0.095):
            g.box(spruce, x + dx, -0.016, 0.0264, 0.0006, 0.215, 0.001)
        for j in range(8 if s < 0 else 2):
            for dx in (-0.073, -0.026, 0.032):
                g.pipe(
                    ink,
                    [
                        (x + dx - 0.012 + i * 0.0024, 0.066 - j * 0.0195 + r.uniform(-0.003, 0.003), 0.0272)
                        for i in range(11)
                    ],
                    0.00046,
                    4,
                )
        k = len(g.v)
        g.sign(ink, "来 校 者 名 簿", x, 0, 0.131, 0.113, 0.015)
        g.transform(k, lambda u, v, w: (u, w, 0.0274))
        for j in range(3):
            g.box(oxblood, x - 0.072 + j * 0.052, 0.09, 0.0271, 0.022, 0.001, 0.0006)
        # Embossed vermilion seal and a fine page number at each lower corner.
        cx = x + 0.074
        cy = 0.066
        for radius in (0.008, 0.0066):
            g.pipe(
                oxblood,
                [(cx + radius * cos(i * tau / 24), cy + radius * sin(i * tau / 24), 0.0273) for i in range(25)],
                0.00046,
                5,
            )
        k = len(g.v)
        g.sign(oxblood, "受", cx, 0, cy, 0.008, 0.008)
        g.sign(ink, "34" if s < 0 else "35", x + s * 0.095, 0, -0.137, 0.015, 0.008)
        for dx, heading in ((-0.074, "日 付"), (-0.025, "氏 名"), (0.031, "訪 問 先"), (0.077, "受 付")):
            g.sign(ink, heading, x + dx, 0, 0.097, 0.023, 0.007)
        g.transform(k, lambda u, v, w: (u, w, 0.0274))
    # Bound gutter, round stitches, two-colour bookmark and brass end stop.
    for side in (-1, 1):
        g.rod(flax, (side * 0.003, -0.151, 0.018), (side * 0.003, 0.151, 0.018), 0.0045, 8)
    for j in range(12):
        y = j * 0.024 - 0.132
        g.rod(oxblood, (-0.004, y, 0.021), (0.004, y, 0.021), 0.0011, 6)
    g.box(oxblood, 0.001, -0.141, 0.023, 0.007, 0.118, 0.002)
    g.box(flax, 0.003, -0.141, 0.024, 0.0008, 0.118, 0.0005)
    g.box(gold, 0.001, -0.199, 0.023, 0.008, 0.004, 0.003)
    for j in range(3):
        g.box(spruce, 0.249, 0.107 - j * 0.051, 0.022, 0.022, 0.028, 0.001)
    # A fountain pen on two small brass saddles.
    for y in (-0.064, 0.036):
        g.rounded(brass, 0.298, y, 0.004, 0.048, 0.014, 0.008, 0.005)
    g.rod(ebonite, (0.298, -0.078, 0.014), (0.298, 0.101, 0.014), 0.006, 12, 0.008)
    g.rod(gold, (0.298, -0.099, 0.014), (0.298, -0.078, 0.014), 0.001, 10, 0.006)
    g.rod(ink, (0.298, -0.098, 0.015), (0.298, -0.083, 0.0192), 0.00039, 6)
    g.ell(ink, 0.298, -0.083, 0.0192, 0.0011, 0.0012, 0.0007, 7)
    for j in range(6):
        y = -0.077 + j * 0.003
        g.rod(brass, (0.298, y, 0.014), (0.298, y + 0.0009, 0.014), 0.0065, 12)
    for y in (0.039, 0.087):
        g.rod(gold, (0.298, y, 0.014), (0.298, y + 0.004, 0.014), 0.0084, 12)
    g.rod(gold, (0.298, 0.046, 0.022), (0.298, 0.089, 0.022), 0.0015, 8)
    return g


def bell():
    g = Detail()
    # Walnut ogee, brass inlay and blackened steel anvil. The button and
    # the 190 mm foot define the interaction bounds, including the centre.
    g.turn(
        pecan, 0, 0,
        [(0, 0.084), (0.003, 0.089), (0.006, 0.092), (0.009, 0.093),
         (0.012, 0.092), (0.017, 0.092), (0.019, 0.089), (0.02, 0.086),
         (0.023, 0.084), (0.026, 0.082), (0.028, 0.077), (0.029, 0.063)],
        48, flat_caps=True,
    )
    g.turn(brass, 0, 0, [(0.011, 0.092), (0.012, 0.094), (0.014, 0.095),
                         (0.016, 0.095), (0.018, 0.092)], 48, flat_caps=True)
    g.turn(iron, 0, 0, [(0.028, 0.054), (0.03, 0.054), (0.033, 0.043), (0.04, 0.04)], 32, flat_caps=True)
    # Flared skirt rolls into a spun dome. A narrow air gap separates
    # its rim from the foot, so the two silhouettes read independently.
    g.turn(
        gold, 0, 0,
        [(0.036, 0.075), (0.037, 0.077), (0.039, 0.078), (0.041, 0.078),
         (0.044, 0.075), (0.046, 0.072), (0.049, 0.071), (0.057, 0.07),
         (0.067, 0.067), (0.076, 0.063), (0.084, 0.057), (0.091, 0.05),
         (0.097, 0.042), (0.102, 0.032), (0.105, 0.023), (0.106, 0.014)],
        48, flat_caps=True,
    )
    g.turn(brass, 0, 0, [(0.105, 0.019), (0.107, 0.019), (0.11, 0.014), (0.111, 0.012)], 32, flat_caps=True)
    g.turn(iron, 0, 0, [(0.11, 0.009), (0.121, 0.008)], 16, flat_caps=True)
    g.turn(brass, 0, 0, [(0.117, 0.01), (0.121, 0.018), (0.123, 0.022), (0.125, 0.024),
                         (0.129, 0.024), (0.132, 0.022), (0.133, 0.019), (0.134, 0.014)],
           32, flat_caps=True)
    for j in range(32):
        angle = j * tau / 32
        x, y = 0.024 * cos(angle), 0.024 * sin(angle)
        g.rod(gold, (x, y, 0.1255), (x, y, 0.129), 0.0006, 5, flat_caps=True)
    return g


def bankers_lamp():
    g = Detail()
    g.turn(pecan, 0, 0, [(0, 0.116), (0.009, 0.129), (0.018, 0.126), (0.024, 0.117)], 32)
    g.turn(
        brass,
        0,
        0,
        [
            (0.02, 0.116),
            (0.028, 0.124),
            (0.039, 0.118),
            (0.061, 0.066),
            (0.068, 0.043),
            (0.08, 0.034),
            (0.098, 0.027),
            (0.115, 0.031),
            (0.128, 0.024),
            (0.269, 0.016),
            (0.286, 0.024),
            (0.307, 0.017),
        ],
        32,
    )
    g.turn(spruce, 0, 0, [(0.035, 0.118), (0.043, 0.104)], 24)
    for s in (-1, 1):
        g.pipe(
            gold,
            [
                (0, 0, 0.271),
                (0.067 * s, 0, 0.287),
                (0.139 * s, 0, 0.293),
                (0.162 * s, 0, 0.303),
                (0.17 * s, 0, 0.332),
                (0.17 * s, 0, 0.397),
            ],
            0.009,
            10,
        )
        g.rod(brass, (s * 0.124, 0, 0.387), (s * 0.183, 0, 0.387), 0.022, 18)
        g.rod(pecan, (s * 0.179, 0, 0.387), (s * 0.19, 0, 0.387), 0.016, 16)
    # Curved double-skinned glass, white inner reflector and brass outer lip.
    n = 24
    for m, rad in ((jade, 0.095), (bright, 0.09)):
        rings = []
        for x, f in (
            (-0.151, 0.72),
            (-0.143, 0.87),
            (-0.129, 0.965),
            (-0.111, 1),
            (0.111, 1),
            (0.129, 0.965),
            (0.143, 0.87),
            (0.151, 0.72),
        ):
            rings.append(
                [(x, f * 0.114 * cos(t), 0.36 + rad * f * sin(t)) for i in range(n + 1) for t in [pi * i / n]]
            )
        indices = [j * (n + 1) + i for j in range(len(rings) - 1) for i in range(n)]
        faces = [(j, j + 1, j + n + 2, j + n + 1) for j in indices]
        if m == bright:
            faces = [face[::-1] for face in faces]
        g.add(m, [p for ring in rings for p in ring], faces, True)
        if m == jade:
            # The pivots need solid cheeks. Keep plane normals off the curved glass.
            g.add(jade, rings[0] + rings[-1], [tuple(reversed(range(n + 1))), tuple(range(n + 1, 2 * n + 2))])
    g.pipe(brass, [(u, v, 0.362) for u, v in arc_rect(0.302, 0.229, 0.044, 7)] + [(0.151, 0.07, 0.362)], 0.003, 8)
    g.rod(bright, (-0.088, 0, 0.375), (0.088, 0, 0.375), 0.027, 18, flat_caps=True)
    # Sleeves connect the tube to the pivots and carry the pull-chain switch.
    for side in (-1, 1):
        g.rod(brass, (side * 0.087, 0, 0.375), (side * 0.139, 0, 0.375), 0.028, 14, 0.019, flat_caps=True)
    g.turn(brass, 0.096, 0, [(0.349, 0.006), (0.358, 0.009)], 10, flat_caps=True)
    g.rod(brass, (0.096, 0, 0.226), (0.096, 0, 0.352), 0.0009, 5)
    for j in range(14):
        g.ell(brass, 0.096, 0, 0.351 - 0.009 * j, 0.0027, 0.0027, 0.004, 7)
    g.ell(pecan, 0.096, 0, 0.219, 0.009, 0.009, 0.014, 11)
    return g


def telephone():
    g = Detail()
    g.rounded(ebonite, 0, 0, 0.028, 0.211, 0.243, 0.056, 0.039, 0.013)
    g.rounded(ebonite, 0, 0.016, 0.06, 0.188, 0.193, 0.061, 0.032, 0.012)
    g.rounded(ebonite, 0, 0.072, 0.092, 0.151, 0.095, 0.073, 0.03, 0.016)
    # Incline the dial towards the receptionist.
    k = len(g.v)
    for m, a, b, u in (
        (brass, 0, 0.009, 0.073),
        (ebonite, 0.008, 0.014, 0.068),
        (brass, 0.013, 0.021, 0.065),
        (paper, 0.02, 0.022, 0.03),
    ):
        g.turn(m, 0, 0, [(a, u), (b, u)], 42)
    for i in range(10):
        a = 0.25 + 0.519 * i
        x, y = 0.05 * cos(a), 0.05 * sin(a)
        g.turn(ebonite, x, y, [(0.02, 0.01), (0.023, 0.01)], 14)
        g.turn(pearl, x, y, [(0.023, 0.007), (0.024, 0.007)], 12)
        index = len(g.v)
        g.sign(ink, str((i + 1) % 10), x, 0, y, 0.0047, 0.0073)
        g.transform(index, lambda u, v, w: (u, w, 0.0244))
    a = 0.379
    g.transform(k, lambda x, y, z: (x, -0.035 + y * cos(a) - z * sin(a), 0.094 + y * sin(a) + z * cos(a)))
    for s in (-1, 1):
        g.rounded(ebonite, 0.051 * s, 0.078, 0.139, 0.022, 0.046, 0.04, 0.01, 0.005)
        g.turn(
            ebonite,
            0.106 * s,
            0.075,
            [(0.101, 0.04), (0.116, 0.043), (0.128, 0.042), (0.141, 0.027), (0.162, 0.021)],
            20,
        )
        g.turn(brass, 0.106 * s, 0.075, [(0.114, 0.044), (0.117, 0.044)], 20)
    g.pipe(
        ebonite,
        [
            (-0.107, 0.075, 0.145),
            (-0.094, 0.075, 0.161),
            (-0.062, 0.075, 0.169),
            (0.062, 0.075, 0.169),
            (0.094, 0.075, 0.161),
            (0.107, 0.075, 0.145),
        ],
        0.018,
        14,
    )
    g.pipe(
        ebonite,
        [(-0.106, 0.075, 0.11), (-0.165, 0.081, 0.052)]
        + [(-0.158 + 0.009 * cos(i * 0.9), 0.081 - 0.0014 * i, 0.019 + 0.009 * sin(i * 0.9)) for i in range(100)]
        + [(-0.091, -0.027, 0.023)],
        0.0028,
        6,
    )
    return g


def reception():
    desk.place("Visitor counter   /   panelled oak and brass", counter)
    desk.place("Guest book   /   ruled leaves and fountain pen", register, -0.071, -0.127, 0.94, 0.043)
    g = Detail()
    g.rounded(pecan, 0, 0, 0.008, 0.18, 0.104, 0.016, 0.013, 0.002)
    g.rounded(brass, 0, 0, 0.017, 0.166, 0.09, 0.007, 0.009, 0.001)
    g.rounded(oxblood, -0.024, 0, 0.021, 0.097, 0.072, 0.005, 0.008, 0.001)
    g.turn(ebonite, 0.052, 0, [(0.02, 0.02), (0.027, 0.02), (0.03, 0.017)], 18)
    g.turn(
        pecan,
        0.052,
        0,
        [
            (0.029, 0.018),
            (0.042, 0.02),
            (0.056, 0.009),
            (0.072, 0.01),
            (0.086, 0.019),
            (0.093, 0.02),
            (0.1, 0.017),
            (0.106, 0.008),
        ],
        18,
    )
    g.turn(brass, 0.052, 0, [(0.042, 0.019), (0.045, 0.018)], 18)
    desk.place("Reception seal   /   stamp and ink pad", g, 0.312, 0.103, 0.94, -0.182)
    desk.place("Desk bell   /   polished brass", bell, 0.384, -0.207, 0.94)
    desk.place("Banker’s lamp   /   jade glass", bankers_lamp, -0.731, -0.165, 0.929, -0.28)
    desk.light(-0.731, -0.165, 1.258, 3, 0.23, (1, 0.812, 0.533), night=5)
    desk.place("Telephone   /   rotary dial", telephone, 0.832, 0.138, 0.929, pi - 0.16)
    desk.place("Clerk   /   bentwood chair", chair, 0, 0.819, 0, -pi / 2)
    drawers = cabinet(2.612, 0.558, 0.965, bay, 4, True, honey)
    for i in range(4):
        drawers.box(walnut, (i - 1.5) * 0.62575, -0.233, 0.507, 0.582, 0.067, 0.733)
    desk.place("Files   /   storage sideboard", drawers, 0, 2.729)
    g = Detail()
    g.face(pecan, 0, 3.021, 1.841, 2.65, 1.648, 0.07, 0.053)
    g.rounded(pecan, 0, 3.021, 0.991, 2.48, 0.074, 0.052, 0.014, 0.003, n=2)
    g.face(honey, 0, 2.978, 1.818, 2.558, 1.61, 0.044, 0.036)
    g.face(brass, 0, 2.949, 1.818, 2.466, 1.499, 0.022, 0.032)
    g.face(spruce, 0, 2.932, 1.818, 2.433, 1.461, 0.017, 0.022)
    for s in (-1, 1):
        g.rounded(upright, 1.289 * s, 2.973, 1.8405, 0.098, 0.131, 1.751, 0.032, 0.005)
        g.turn(brass, 1.289 * s, 2.973, [(2.707, 0.048), (2.718, 0.064), (2.731, 0.062),
                                        (2.74, 0.041), (2.756, 0.036)], 16, caps=(False, False))
        g.turn(gold, 1.289 * s, 2.973, [(2.756, 0.036), (2.773, 0.052), (2.794, 0.054),
                                       (2.83, 0.036), (2.86, 0.006)], 16, flat_caps=True, caps=(False, True))
        for z in (1.083, 2.576):
            g.turn(brass, 1.289 * s, 2.973, [(z, 0.046), (z + 0.009, 0.067), (z + 0.036, 0.067),
                                             (z + 0.045, 0.046)], 16, caps=(False, False))
        for j in range(3):
            book(g, s * 0.866, 2.61, 0.965 + 0.039 * j, 0.054 * j, (oxblood, navy, spruce)[j], 0.039, 0.218, 0.306)
    desk.place("Map surround   /   framed mahogany", g)
    chart = map_panel()

    # Shorten the outdoor board's feet for the cabinet and leave the map at eye level.
    def mount(u, v, w):
        return (0.741 * u, 2.858 + 0.45 * v, (0.965 + 0.42 * w if w < 0.4 else 0.555 + 0.748 * w))

    chart.transform(0, mount)
    desk.place("Local campus directory   /   visitor edition", chart)
    desk.light(0, 2.411, 2.663, 19, 1.32, (1, 0.947, 0.821), night=32, tilt=0.533)
    desk.light(0, 0, 3.713, 86, 2.41, (1, 0.939, 0.851), night=61)
    g = Detail()
    g.rounded(pecan, 0, 0, 0.009, 0.373, 0.122, 0.018, 0.008)
    g.face(brass, 0, 0, 0.084, 0.358, 0.132, 0.023, 0.011)
    g.face(spruce, 0, -0.014, 0.084, 0.348, 0.122, 0.008, 0.009)
    g.sign(ivory, "お客様受付", 0, -0.019, 0.104, 0.251, 0.046)
    g.sign(vellum, "VISITOR  CHECK-IN", 0, -0.019, 0.053, 0.273, 0.023)
    desk.place("Check-in   /   enamel sign", g, 0.814, -0.277, 0.929)
    desk.place("Kentia   /   brass planter", planter, -0.603, 1.844, 0).scale = (0.76,) * 3


def indoor_shoes(m):
    g = Detail()
    for s in (-1, 1):
        x = s * 0.068
        contour = []
        for i in range(32):
            a = i * tau / 32
            contour.append((x + 0.056 * cos(a) * (1 + 0.089 * sin(a) - 0.064 * cos(2 * a)), 0.145 * sin(a)))
        g.skin(rib, [[(u, v, h) for u, v in contour] for h in (0, 0.009)])
        g.skin(m, [[(u, v, h) for u, v in contour] for h in (0.009, 0.017)])
        g.skin(flax, [[(x + (u - x) * 0.931, 0.932 * v, h) for u, v in contour] for h in (0.017, 0.02)])
        g.pipe(m, [(u, v, 0.019) for u, v in contour + [contour[0]]], 0.003, 6)
        # The instep is open at the heel, with a rolled cord at the cut edge.
        verts = []
        for j in range(13):
            t = j / 12
            for i in range(13):
                a = pi * i / 12
                v = 0.145 * t - 0.013 * (1 - t) * sin(a)
                h = 0.017 + (0.067 - 0.032 * t) * sin(a) * (1 - t * t) ** 0.4
                verts.append((x + 0.054 * cos(a) * (1 - t * t) ** 0.5, v, h))
        g.add(m, verts, [(k, k + 1, k + 14, k + 13) for k in range(156) if k % 13 != 12], True)
        g.pipe(vellum, verts[:13], 0.003, 7)
        g.pipe(m, verts[46:51], 0.0019, 6)
    return g


def slipper_rack():
    rack = Site(hall, "Visitor slippers   /   genkan", (-4.238, 115.172, floor), pi)
    g = Detail()
    g.rounded(pecan, 0, 0, 0.056, 2.883, 0.361, 0.111, 0.036, 0.006)
    g.box(walnut, 0, 0.178, 0.556, 2.898, 0.026, 0.992)
    for row in range(5):
        z = 0.11 + 0.227 * row
        g.rounded(honey, 0, 0, z, 2.912, 0.411, 0.028, 0.012, 0.004)
        g.box(bay, 0, -0.199, z, 2.903, 0.023, 0.038)
        if row < 4:
            for j in range(9):
                g.box(upright, (j - 4) * 0.359, 0.007, z + 0.117, 0.024, 0.376, 0.22)
            for j in range(8):
                x = (j - 3.5) * 0.359
                m = (peach, navy_cotton, quilt, navy_cotton)[row]
                g.face(brass, x, -0.214, z, 0.069, 0.027, 0.004, 0.002)
                for i, digit in enumerate(f"{row * 8 + j + 1:02}"):
                    g.sign(pecan, digit, x + (i - 0.5) * 0.016, -0.217, z, 0.011, 0.016)
                if row * 8 + j not in (0, 3, 10, 14, 19, 23, 28):
                    rack.place(
                        "Pair   /   bound slippers",
                        lambda m=m: indoor_shoes(m),
                        x + r.uniform(-0.026, 0.021),
                        r.uniform(-0.023, 0.002),
                        z + 0.014,
                        r.uniform(-0.085, 0.085),
                        key=("lobby", m.name),
                    )
    for side in (-1, 1):
        g.rounded(pecan, side * 1.464, 0, 0.562, 0.07, 0.422, 1.019, 0.019, 0.004)
        g.box(brass, side * 1.464, -0.212, 0.555, 0.007, 0.004, 0.846)
    g.rounded(bay, 0, 0, 1.059, 3.074, 0.479, 0.057, 0.043, 0.009)
    g.rounded(brass, 0, 0, 1.033, 3.051, 0.454, 0.008, 0.039)
    g.rounded(pecan, 0, -0.077, 1.1, 0.85, 0.174, 0.029, 0.016)
    g.face(spruce, 0, -0.089, 1.211, 0.821, 0.217, 0.031, 0.016)
    g.sign(ivory, "来客用スリッパ", 0, -0.106, 1.247, 0.578, 0.079)
    g.sign(vellum, "G U E S T    S L I P P E R S", 0, -0.106, 1.154, 0.482, 0.031)
    rack.place("Numbered walnut cubbies", g)
    for s in (-1, 1):
        rack.place(
            "Palms   /   small porcelain pot", lambda s=s: planter(s + 1), s * 1.193, 0, 1.088, key=("desk-pot", s)
        ).scale = (0.38,) * 3
    rack.light(0, -1, 3.318, 98, 2.058, night=58)


def visitor_seat():
    g = Detail()
    for s in (-1, 1):
        x = 1.124 * s
        g.box(bay, x, 0, 0.331, 0.104, 0.443, 0.115)
        g.rod(upright, (x, -0.206, 0.113), (x, 0.206, 0.113), 0.024)
        for t in (-1, 1):
            y = t * 0.178
            g.turn(
                upright,
                x,
                y,
                [
                    (0, 0.035),
                    (0.018, 0.039),
                    (0.036, 0.044),
                    (0.051, 0.037),
                    (0.095, 0.033),
                    (0.106, 0.041),
                    (0.119, 0.042),
                    (0.138, 0.034),
                    (0.226, 0.025),
                    (0.257, 0.031),
                    (0.277, 0.049),
                    (0.398, 0.05),
                ],
                18,
            )
            g.turn(brass, x, y, [(0.016, 0.04), (0.034, 0.045)], 18)
        g.box(bay, 0, 0.156 * s, 0.331, 2.24, 0.052, 0.073)
    g.rod(bay, (-1.121, 0, 0.112), (1.121, 0, 0.112), 0.024)
    g.rounded(pecan, 0, 0, 0.387, 2.544, 0.533, 0.054, 0.062, 0.007)
    for j in (-1, 0, 1):
        x = 0.824 * j
        rings = []
        for h, dr in ((0.406, 0.034), (0.425, 0.003), (0.441, 0), (0.46, 0.002), (0.486, 0.015), (0.495, 0.043)):
            rings.append([(x + u, v, h) for u, v in arc_rect(0.814 - 2 * dr, 0.517 - 2 * dr, 0.071 - dr, 6)])
        g.skin(quilt, rings)
        edge = arc_rect(0.814, 0.517, 0.071, 8)
        g.pipe(flax, [(x + u, v, 0.453) for u, v in edge + [edge[0]]], 0.0029, 6)
        for i in range(6):
            g.rod(brass, (x + (i - 2.5) * 0.127, -0.25, 0.387), (x + (i - 2.5) * 0.127, -0.27, 0.387), 0.007, 10)
    return g


def umbrella(g, m, a, dx, dy, h):
    k = len(g.v)
    g.turn(iron, 0, 0, [(0, 0.003), (0.061, 0.007), (0.062, 0.004), (0.795, 0.004)], 10)
    rings = []
    for z, R in (
        (0.061, 0.006),
        (0.142, 0.014),
        (0.35, 0.024),
        (0.489, 0.028),
        (0.601, 0.035),
        (0.69, 0.048),
        (0.748, 0.036),
    ):
        ring = []
        for i in range(40):
            t = i * tau / 40 + z * 0.673
            r = R * (0.824 + 0.145 * cos(i * tau / 5) + 0.047 * sin(i * tau / 5))
            ring.append((r * cos(t), r * sin(t), z + (0.014 * sin(i * tau / 5) if z > 0.74 else 0)))
        rings.append(ring)
    g.skin(m, rings)
    for i in range(0, 40, 5):
        g.pipe(m, [q[i] for q in rings], 0.0022, 5)
    g.turn(m, 0, 0, [(0.483, 0.029), (0.509, 0.029)], 16)
    g.rod(brass, (0, -0.027, 0.497), (0, -0.034, 0.497), 0.006, 10)
    g.turn(gold, 0, 0, [(0.746, 0.018), (0.758, 0.021), (0.776, 0.013)], 14)
    g.pipe(
        upright if m != peach else biscuit,
        [(0, 0, 0.771), (0, 0, 0.871)]
        + [(0.043 - 0.043 * cos(t), 0, 0.884 + 0.045 * sin(t)) for i in range(17) for t in [i * pi / 16]]
        + [(0.086, 0, 0.851)],
        0.011,
        10,
    )
    g.transform(k, lambda u, v, w: (u, v, w * h))
    g.spin(k, dx, dy, 0.059, a)


def umbrellastand():
    g = Detail()
    g.rounded(pecan, 0, 0, 0.03, 0.553, 0.372, 0.058, 0.042, 0.007)
    g.rounded(zinc, 0, 0, 0.058, 0.518, 0.329, 0.005, 0.026, 0.002)
    for s in (-1, 1):
        for t in (-1, 1):
            x, y = 0.246 * s, 0.151 * t
            g.turn(
                brass,
                x,
                y,
                [(0.03, 0.022), (0.073, 0.025), (0.087, 0.012), (0.579, 0.012), (0.594, 0.018), (0.618, 0.011)],
                14,
            )
            g.ell(upright, x, y, 0.62, 0.021, 0.021, 0.022, 12)
    for z in (0.119, 0.561, 0.591):
        edge = arc_rect(0.509, 0.318, 0.027, 4)
        g.pipe(brass, [(x, y, z) for x, y in edge + [edge[0]]], 0.009, 9)
    for i in range(3):
        x = 0.126 * (i - 1)
        g.rod(brass, (x, -0.151, 0.56), (x, 0.151, 0.56), 0.007)
    g.rod(brass, (-0.249, 0, 0.56), (0.249, 0, 0.56), 0.006)
    for i, m in enumerate((navy_cotton, spruce, oxblood, navy_cotton, peach)):
        umbrella(
            g,
            m,
            (0.52, 2.61, 1.17, 2.33, 3.58)[i],
            0.126 * ((0, 1, 2, 3, 1)[i] - 1.5),
            0.081 * (1 if i in (1, 2) else -1),
            (0.882, 1.068, 0.978, 1.03, 0.953)[i],
        )
    return g


def matting():
    g = Detail()
    g.rounded(rib, 0, 0, 0.003, 2.024, 1.523, 0.006, 0.067, 0.002)
    g.rounded(felt, 0, 0, 0.007, 2.009, 1.493, 0.005, 0.054, 0.001)
    for w, d in ((1.947, 1.441), (1.906, 1.403)):
        edge = arc_rect(w, d, 0.031, 5)
        g.pipe(vellum, [(x, y, 0.009) for x, y in edge + [edge[0]]], 0.0029, 6)
    for j in range(2):
        for sign in (-1, 1):
            g.box(quilt, 0, sign * (0.529 + 0.046 * j), 0.009, 1.822, 0.027, 0.0016)
    # The academy motif and border sit in the pile of a removable mat.
    i = len(g.v)
    g.sign(flax, "T R A C E N   A C A D E M Y", 0, 0, -0.262, 1.51, 0.094)
    g.transform(i, lambda x, y, z: (x, z, 0.0101))
    i = len(g.v)
    insignia(g, 0, 0.173, 0.331)
    g.transform(i, lambda x, y, z: (x, z, 0.011 - y * 0.031))
    return g


slipper_rack()
# Recess the backing below the parquet while retaining the binding and crest.
lobby.place("Entrance   /   bound edge mat", matting, 0, 116.441, -0.005)
lobby.place("Waiting bench   /   waxed bay and fern brocade", visitor_seat, -4.207, 117.024)
lobby.place("Umbrellas   /   brass and zinc", umbrellastand, -2.176, 115.382)
lobby.place("Planter   /   west arch", lambda: planter(3), -5.839, 117.141).scale = (0.772,) * 3


def soffit(g, s, base):
    """Closed plaster soffit follows the incline, beneath every tread nose."""
    pitch = 2.275 / 4.42
    x = -s * 1.349
    z = base + (0.175 if s > 0 else 4.55)

    def grade(y):
        return z + s * (y - 121.5) * pitch

    lo, hi = 121.525, 125.92
    i = len(g.v)
    g.box(lime, x, (lo + hi) / 2, -0.334, 2.637, hi - lo, 0.069)
    g.transform(i, lambda u, v, w: (u, v, w + grade(v)))
    for side in (-1, 1):
        a = x + 1.274 * side
        g.rod(walnut, (a, lo, grade(lo) - 0.341), (a, hi, grade(hi) - 0.341), 0.061, 6)
    for offset, m, radius in ((0.21, trim, 0.024), (0.32, ivory, 0.019)):
        edge = arc_rect(2.615 - offset * 2, 4.355 - offset * 2, 0.206, 3)
        g.pipe(m, [(x + u, 123.716 + v, grade(123.716 + v) - 0.369) for u, v in edge + [edge[0]]], radius, 7)


def rail_tip(g, x, y, z, end, rise):
    """Turn the plug along the axis of the paired rails in rooms.stairs."""
    length = hypot(4.475, 2.275)
    dy, dz = end * 4.475 / length, end * rise * 2.275 / length
    start = len(g.v)
    g.turn(brass, 0, 0, [(-0.018, 0.076), (-0.014, 0.083), (-0.002, 0.083), (0.003, 0.08)], 16, flat_caps=True)
    g.turn(
        bay,
        0,
        0,
        [(0, 0.076), (0.017, 0.074), (0.041, 0.058), (0.056, 0.032), (0.059, 0.016)],
        16,
        flat_caps=True,
    )
    g.transform(start, lambda u, v, w: (x + u, y + dz * v + dy * w, z - dy * v + dz * w))


def rail_saddle(g, u, y, rail_z, s):
    start = len(g.v)
    g.turn(brass, 0, 0, [(-0.045, 0.076), (-0.041, 0.081), (-0.033, 0.081),
                          (-0.028, 0.078), (0.028, 0.078), (0.033, 0.081),
                          (0.041, 0.081), (0.045, 0.076)], 16, flat_caps=True)
    length = hypot(4.475, 2.275)
    dy, dz = 4.475 / length, s * 2.275 / length
    g.transform(start, lambda a, b, c: (u + a, y + b * dz + c * dy, rail_z - b * dy + c * dz))
    for side in (-1, 1):
        g.rod(brass, (u + side * 0.074, y, rail_z),
              (u + side * 0.087, y, rail_z), 0.018, 12, 0.013, flat_caps=True)


def landing_shoe(g):
    """Pair the two newels under the return with a curved bronze saddle."""
    for side in (-1, 1):
        foot = (side * 0.19, 125.829, step / 2 + 0.656)
        heel = (side * 0.19, 125.953, step / 2 + 0.934)
        g.rod(brass, foot, heel, 0.021, 12, 0.032, flat_caps=True)
        g.rod(brass, (foot[0], 125.81, foot[2]), (foot[0], 125.86, foot[2]), 0.043, 16, flat_caps=True)
    # Roll a raised bead into the apron. Both ends seat in the angled stays.
    rings = []
    for i in range(33):
        a = pi * i / 32
        rings.append([
            (-r * cos(a), 125.945 + r * sin(a), step / 2 + z - 0.055)
            for r, z in ((0.174, 0.878), (0.207, 0.878), (0.211, 0.882),
                         (0.211, 0.887), (0.206, 0.891), (0.206, 0.91), (0.174, 0.91))
        ])
    g.skin(brass, rings, caps=False)


def wainscot(g, s, base):
    """Ascent and return share the same pitch and meet at the half-landing."""
    x = -2.668 * s
    pitch = 2.275 / 4.42
    z = base + 2.367 - s * 2.275
    i = len(g.v)
    g.box(sage, x, 123.71, 0.472, 0.042, 4.407, 0.977)
    for offset, h, w, m in (
        (0.061, 0.168, 0.082, teak),
        (0.171, 0.032, 0.089, walnut),
        (0.968, 0.071, 0.082, teak),
        (1.018, 0.032, 0.097, honey),
    ):
        g.box(m, x, 123.71, offset, w, 4.42, h)
    for j in range(5):
        g.box(teak, x + s * 0.017, 121.534 + j * 1.08, 0.561, 0.043, 0.046, 0.793)
    g.transform(i, lambda u, v, w: (u, v, w + z + s * pitch * (v - 121.5)))
    z = base + 2.367
    g.box(sage, x, 126.642, z + 0.453, 0.04, 1.444, 1.056)
    for h, w, t, m in ((0.004, 0.077, 0.207, teak), (0.968, 0.083, 0.071, teak), (1.018, 0.094, 0.032, honey)):
        g.box(m, x, 126.642, z + h, w, 1.455, t)
    # Twin anti-slip inlays follow the 13 noses on each return flight.
    # The tread carries the load. Only expose the crown and rolled edges.
    for j in range(13):
        y = 121.67 + j * 0.34 if s > 0 else 125.75 - j * 0.34
        z = base + (0 if s > 0 else step / 2) + (j + 1) * 0.175
        for setback in (0.135, 0.168):
            profile = ((-0.006, 0), (-0.004, 0.0012), (0.004, 0.0012), (0.006, 0))
            points = [
                (-1.348 * s + dx, y - s * setback + dy, z + dz)
                for dx in (-1.05, 1.05) for dy, dz in profile
            ]
            g.add(brass, points, [(i, i + 4, i + 5, i + 1) for i in range(3)] + [(0, 1, 2, 3), (7, 6, 5, 4)])
    # A fluted newel sleeve around each original post.
    for post in (-1, 1):
        u = -1.348 * s + post * 1.158
        rail_tip(g, u, 121.47, base + 1 + (step if s < 0 else 0), -1, s)
        if post != s:
            rail_tip(g, u, 125.945, base + 1 + step / 2, 1, s)
        elif s == 1:
            landing_shoe(g)
        # Cast saddle and ferrule at the three intermediate rail joints.
        for j in (3, 6, 9):
            y = 121.67 + 0.34 * j if s > 0 else 125.75 - 0.34 * j
            rail_z = base + 1 + step / 2 + s * (y - 125.945) * step / (2 * 4.475)
            rail_saddle(g, u, y, rail_z, s)
        for y, h in ((121.67, 0.175 if s > 0 else step), (125.75, 2.275 if s > 0 else 2.45)):
            z = base + h
            for dz, w, d, m in (
                (0.098, 0.173, 0.196, walnut),
                (0.197, 0.191, 0.044, bay),
                (0.772, 0.143, 0.033, bay),
                (0.816, 0.161, 0.024, brass),
                (0.914, 0.171, 0.039, bay),
            ):
                g.rounded(m, u, y, z + dz, w, w, d, 0.008, 0.003, n=2)
            # Pin the stepped cap through both cheeks with a turned brass boss.
            for face in (-1, 1):
                k = len(g.v)
                g.turn(brass, 0, 0, [(0.079, 0.031), (0.084, 0.033), (0.087, 0.027),
                                     (0.087, 0.019), (0.094, 0.014)], 12, flat_caps=True, caps=(False, True))
                g.v[k:] = [(u + face * c, y + b, z + 0.863 - face * a) for a, b, c in g.v[k:]]
            # The middle flute rides the forward picket, 47.5 mm proud of the post.
            for q, front in ((-0.036, 0.066), (0, 0.1135), (0.036, 0.066)):
                g.box(honey, u + q, y - front, z + 0.493, 0.012, 0.011, 0.513)
            g.rod(brass, (u, y - 0.114, z + 0.655), (u, y - 0.126, z + 0.655), 0.011, 10, flat_caps=True)


def undercroft():
    g = Detail()
    for x in (0.846, 1.85):
        g.face(bay, x, 0, 1.135, 0.996, 2.226, 0.104, 0.02)
        for z, h in ((0.494, 0.708), (1.519, 1.127)):
            g.face(walnut, x, -0.063, z, 0.808, h, 0.028)
            g.face(pecan, x, -0.083, z, 0.764, h - 0.049, 0.019)
            g.face(bay, x, -0.094, z, 0.717, h - 0.104, 0.019)
        u = 1.217 if x < 1 else 1.48
        g.face(brass, u, -0.105, 1.113, 0.072, 0.211, 0.023, 0.016)
        g.rod(brass, (u, -0.112, 1.134), (u, -0.175, 1.134), 0.017)
        g.ell(brass, u, -0.179, 1.134, 0.028, 0.023, 0.028)
    for x in (0.177, 2.519):
        g.box(lime, x, 0.05, 1.273, 0.342, 0.152, 2.546)
        g.box(teak, x, -0.051, 1.158, 0.11, 0.128, 2.317)
    g.box(lime, 1.348, 0.05, 2.397, 2.116, 0.143, 0.344)
    g.box(pecan, 1.348, -0.049, 2.273, 2.413, 0.167, 0.139)
    g.face(brass, 1.348, -0.141, 2.26, 0.657, 0.119, 0.016)
    g.sign(pecan, "備 品 庫", 1.348, -0.153, 2.26, 0.312, 0.066)
    stairs.place("Stores   /   under-stair doors", g, 0, 124.365, floor, bevel=0.003)


def wayfinding():
    for k in range(3):
        z = floor + step * k
        for s in (-1, 1):
            g = Detail()
            g.face(pecan, 0, 0, 0, 1.799, 0.292, 0.079, 0.028)
            g.face(brass, 0, -0.041, 0, 1.76, 0.251, 0.009, 0.02)
            g.face(spruce, 0, -0.048, 0, 1.738, 0.227, 0.007, 0.019)
            title = ("図 書 室", "閲 覧 室", "閲 覧 室")[k]
            g.sign(ivory, title, -0.303, -0.056, 0, 0.529, 0.091)
            g.sign(vellum, ("LIBRARY", "READING ROOM", "READING ROOM")[k], 0.256, -0.056, 0, 0.445, 0.046)
            g.box(ivory, 0.678, -0.055, -0.01, 0.011, 0.005, 0.093)
            for t in (-1, 1):
                g.rod(ivory, (0.678, -0.056, 0.041), (0.678 + t * 0.041, -0.056, 0.003), 0.007)
            for t in (-1, 1):
                g.box(brass, 0.68 * t, 0, 0.37, 0.019, 0.018, 0.481)
                g.turn(brass, 0.68 * t, 0, [(0.561, 0.014), (0.578, 0.018), (0.587, 0.04), (0.596, 0.042)], 12)
            stairs.place("Reading room   /   direction", g, s * 4.467, 121.09, z + 3.422)
        if k == 2:
            continue
        g = Detail()
        for s in (-1, 1):
            soffit(g, s, 0)
            wainscot(g, s, 0)
        stairs.place("Main stairs   /   panelled landings and rake mouldings", g, 0, 0, z, key="lobby-landing")
    undercroft()


reception()
wayfinding()
close()
DISTRICT_VIEWS = [
    ("reception", "Reception and campus directory", (-1.633, 118.297, 1.603), (3.396, 116.205, 1.344), 26),
    ("register", "Visitor register and desk bell", (1.621, 116.081, 1.82), (2.983, 116.49, 1.253), 33),
    ("genkan", "Slippers and the waiting bench", (-0.727, 119.473, 1.509), (-3.792, 115.68, 0.927), 24),
]
