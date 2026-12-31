"""Furnish the bedroom bays with their own floor and fabric variants."""

from math import cos, pi, sin, sqrt, tau

import numpy as np
from craft import Mesh, bronze, iron, oak, sill, teak
from joinery import Form
from lodgings.fittings import board, message_board, patch, pillow, plant, puff, tenon
from lodgings.site import (
    ash,
    at_house,
    bluepaint,
    cedar,
    celery,
    citrus,
    corn,
    cotton,
    flax,
    ink,
    jade,
    join,
    leaf,
    linen,
    night_glow,
    nightlight,
    orchid,
    petal,
    place_many,
    prints,
    rice,
    steel,
    stories,
    wool,
)


class Bedroom(Form):
    """Unbevelled shared rooms. Omit small faces inside opaque casework."""

    def __init__(self):
        super().__init__()
        self.blocks = []
        self.books = set()

    def box(self, m, x, y, z, w, d, h, ang=0):
        if not ang:
            self.blocks.append(len(self.v))
        super().box(m, x, y, z, w, d, h, ang)

    def finish(self, *args, **kwargs):
        # Read the final vertices after the twin-room cabinets have been
        # narrowed. All eight corners of each block share that transform.
        points = np.asarray(self.v)
        blocks = points[np.asarray(self.blocks)[:, None] + np.arange(8)]
        low = blocks.min(axis=1) + 0.003
        high = blocks.max(axis=1) - 0.003
        keep, smooth = [], set(self.smooth)
        for i, face in enumerate(self.f):
            vertices = points[list(face)]
            lo, hi = vertices.min(axis=0), vertices.max(axis=0)
            a, b, c = hi - lo
            # Keep the larger faces used by the contact shell and every
            # boundary point. The 3 mm inset allows for the joint survey.
            if i in self.books or a * b + b * c + c * a >= 0.15 or not ((lo > low) & (hi < high)).all(axis=1).any():
                keep.append(i)
        self.f = [self.f[i] for i in keep]
        self.indices = [self.indices[i] for i in keep]
        self.smooth = [j for j, i in enumerate(keep) if i in smooth]
        return super().finish(*args, **kwargs)


def raised_case(m, material, x, y, bottom, top, width, depth):
    """Set the carcass on its recessed foot, preserving the worktop height."""
    m.box(material, x, y, (top + bottom) / 2, width, depth, top - bottom)


def wardrobe(m, x, y):
    raised_case(m, teak, x, y, 0.076, 2.1185, 1.601, 0.58)
    m.box(oak, x, y, 0.038, 1.528, 0.548, 0.076)
    for s in (-1, 1):
        # The pin and leaf sit proud of the door face at Y - 0.3165.
        for h in (0.269, 1.833):
            m.box(bronze, x + 0.74 * s, y - 0.319, h, 0.044, 0.006, 0.077)
            m.turn(steel, x + 0.759 * s, y - 0.322, [
                (h - 0.048, 0.01), (h + 0.044, 0.01), (h + 0.049, 0.006),
            ], 7, flat_caps=True)
        m.box(cedar, x + 0.385 * s, y - 0.288, 1.097, 0.748, 0.057, 1.967)
        m.box(oak, x + 0.385 * s, y - 0.319, 1.079, 0.643, 0.019, 1.793)
        # Two return posts seat the grip in the inset panel at Y - 0.3285.
        u = x + 0.081 * s
        m.turn(steel, u, y - 0.374, [(0.934, 0.011), (1.162, 0.011)], 8, flat_caps=True)
        for z in (0.944, 1.152):
            m.rod(bronze, (u, y - 0.3285, z), (u, y - 0.337, z), 0.026, 8, 0.019, flat_caps=True)
            tenon(m, steel, (u, y - 0.337, z), (u, y - 0.374, z), 0.014, 7, 0.009)
    board(m, ash, x, y, 2.138, 1.652, 0.626, 0.046, 0.033, 0.006, 2)
    for i in (-1, 1):
        m.box(corn if i < 0 else flax, x + i * 0.34, y, 2.309, 0.574, 0.476, 0.296)
        m.box(cedar, x + i * 0.34, y, 2.457, 0.585, 0.492, 0.031)
        m.box(rice, x + i * 0.34, y - 0.244, 2.307, 0.203, 0.016, 0.071)


def cot(m, x, y, side):
    m.box(wool, x + 0.019 * side, y + 1.146, 0.0115, 1.237, 2.178, 0.023)
    # Keep the woven border clear of the outer bed shoe.
    for off in (-0.599, 0.599):
        m.box(flax, x + 0.019 * side + off, y + 1.146, 0.025, 0.022, 2.097, 0.004)
    m.box(cedar, x, y + 1.068, 0.224, 1.059, 2.016, 0.318)
    for i in range(3):
        m.box(ash, x - side * 0.537, y + 0.418 + 0.65 * i, 0.217, 0.036, 0.614, 0.254)
        m.box(iron, x - side * 0.563, y + 0.418 + 0.65 * i, 0.242, 0.016, 0.152, 0.024)
    for s in (-1, 1):
        for t, h in [(0, 1.115), (2.11, 0.548)]:
            # The rear feet meet the floor, the front pair land on the 23 mm rug.
            u, v = x + s * 0.533, y + t
            base = 0.023 if t else 0
            m.turn(ink, u, v, [(base, 0.036), (base + 0.027, 0.034)], 8, caps=(False, True), flat_caps=True)
            profile = [
                (base + 0.022, 0.032),
                (h - 0.035, 0.032),
                (h - 0.029, 0.039),
                (h - 0.014, 0.039),
                (h - 0.005, 0.033),
                (h, 0.018),
            ]
            m.turn(steel, u, v, profile, 8, caps=(False, True), flat_caps=True)
    for distance in (0, 2.109):
        m.box(steel, x, y + distance, 0.405, 1.061, 0.053, 0.126)
    # Terminate each picket inside the curved tube, including the outer pair.
    rx, rz, spring = 0.67, 0.332, 0.841
    for i in range(-2, 3):
        dx = i * 0.169
        crown = spring + rz * sqrt(1 - (dx / rx) ** 2)
        tenon(m, steel, (x + dx, y, 0.429), (x + dx, y, crown), 0.015, 7)
    bow = [pi * (0.205 + 0.59 * i / 14) for i in range(15)]
    m.pipe(steel, [(x + rx * cos(a), y, spring + rz * sin(a)) for a in bow], 0.019, 8)
    # Flatten the loaded underside onto the cedar base. Keep the pillow
    # contact plane at 592.5 mm and the same overhang above the drawers.
    puff(m, cotton, x, y + 1.078, 0.48775, 1.082, 2.051, 0.2095)
    # Both cushions sit on the mattress. Their adjoining folds follow the
    # same shallow slope between 650 and 730 mm above the bedroom floor.
    pillow(m, rice, x, y, 0.941, [
        (0.5925, 0.121, 0.398, 0.741), (0.607, 0.076, 0.431, 0.907),
        (0.65, 0.043, 0.439, 0.988), (0.685, 0.038, 0.423, 1),
        (0.73, 0.047, 0.402, 0.991), (0.783, 0.071, 0.361, 0.936),
        (0.809, 0.134, 0.286, 0.781), (0.816, 0.171, 0.252, 0.526),
    ])
    pillow(m, corn, x - side * 0.178, y, 0.421, [
        (0.5925, 0.471, 0.519, 0.689), (0.61, 0.455, 0.542, 0.924),
        (0.65, 0.4392, 0.55, 0.978), (0.73, 0.4022, 0.552, 1),
        (0.859, 0.342, 0.507, 0.989), (0.94, 0.325, 0.446, 0.947),
        (0.968, 0.337, 0.404, 0.818), (0.973, 0.356, 0.389, 0.43),
    ])
    rows = []
    for j in range(15):
        v = j / 14
        t = max(0, v - 0.81) / 0.19
        row = []
        for i in range(15):
            u = (i - 7) / 7
            cur = max(0, (abs(u) - 0.699) / 0.301)
            edge = (1 if u > 0 else -1) * min(0.566, 0.75 * abs(u)) + 0.019 * u * cur
            row.append(
                (
                    x + edge,
                    y + 0.57 + 1.522 * min(1, v / 0.81) + 0.059 * t + 0.014 * cos(8 * u),
                    0.621
                    + 0.019 * sin(u * 11 + v * 9)
                    + 0.008 * sin(u * 21 + v * 10)
                    - 0.237 * cur * cur
                    - 0.192 * t * t,
                )
            )
        rows.append(row)
    patch(m, linen, rows)
    # The hem follows the duvet at the sides and foot, with woven contrast bands.
    throw = [[(u + 0.005 * (u - x), v + 0.003, w + 0.014) for u, v, w in row] for row in rows[7:13]]
    patch(m, corn, throw)
    for j in (1, 3):
        patch(
            m,
            flax,
            [
                [(u, v, w + 0.003) for u, v, w in throw[j]],
                [
                    (u * 0.75 + a * 0.25, v * 0.75 + b * 0.25, w * 0.75 + c * 0.25 + 0.003)
                    for (u, v, w), (a, b, c) in zip(throw[j], throw[j + 1])
                ],
            ],
        )


def writing_corner(m, side, y):
    x = 2.032 * side
    for t in (-1, 1):
        m.box(teak, x, y + 0.743 * t, 0.026, 0.587, 0.068, 0.052)
    board(m, ash, x, y, 0.784, 0.684, 1.614, 0.059, 0.047, 0.007, 3)
    for t in (-1, 1):
        m.box(oak, x, y + 0.743 * t, 0.407, 0.61, 0.065, 0.739)
        m.box(cedar, x + 0.148 * side, y + 0.743 * t, 1.398, 0.383, 0.062, 1.23)
    m.box(cedar, x + 0.312 * side, y, 1.378, 0.041, 1.516, 1.186)
    for h in (1.451, 2.017):
        m.box(cedar, x + 0.143 * side, y, h, 0.363, 1.552, 0.046)
    m.box(cedar, x, y + 0.474, 0.405, 0.612, 0.524, 0.725)
    for i in range(3):
        m.box(ash, x - side * 0.302, y + 0.478, 0.187 + i * 0.223, 0.041, 0.483, 0.204)
        m.box(ink, x - side * 0.34, y + 0.478, 0.209 + i * 0.226, 0.039, 0.162, 0.024)
    # The graphite lines follow the rotation of the open pad.
    for j in range(6):
        v = 0.098 - 0.035 * j
        m.add(sill, [
            (x + a * cos(0.117) - b * sin(0.117), y + 0.046 + a * sin(0.117) + b * cos(0.117), 0.8397)
            for a, b in ((-0.092, v), (0.092, v), (0.092, v + 0.002), (-0.092, v + 0.002))
        ], [(0, 1, 2, 3)])

    # Maple lipping and folded bookend. The foot rests in the space
    # between the last volume and the lidded stationery box.
    for h in (1.451, 2.017):
        m.box(ash, x - 0.044 * side, y, h, 0.011, 1.552, 0.031)
    m.box(steel, x + 0.164 * side, y - 0.056, 1.576, 0.212, 0.006, 0.204)
    m.box(steel, x + 0.164 * side, y - 0.006, 1.477, 0.212, 0.094, 0.006)

    # The book and spine label move together at runtime. Keep both sealed.
    first = len(m.f)
    for i in range(8):
        h = 0.287 + 0.058 * cos(4.3 * i)
        m.box(prints[i], x + 0.166 * side, y - 0.627 + i * 0.076, 1.474 + h / 2, 0.27, 0.071, h)
        m.box(flax, x + 0.0255 * side, y - 0.627 + i * 0.076, 1.553, 0.011, 0.054, 0.052)
    m.books.update(range(first, len(m.f)))
    m.box(petal, x + 0.18 * side, y + 0.355, 1.6425, 0.277, 0.595, 0.337)
    m.box(flax, x + 0.18 * side, y + 0.355, 1.8225, 0.293, 0.602, 0.023)
    for j in range(4):
        m.box(
            (flax, citrus, petal)[j % 3],
            x + 0.285 * side,
            y - 0.445 + j * 0.153,
            1.203 + 0.044 * sin(j * 2),
            0.031,
            0.127,
            0.165,
        )
    # A cranked arm enters the socket from above, leaving the frosted
    # lens clear. A brass switch sits on the flat of the glazed foot.
    m.turn(jade, x, y - 0.476, [(0.8135, 0.12), (0.819, 0.12), (0.83, 0.107)],
           12, caps=(False, True), flat_caps=True)
    m.turn(bronze, x, y - 0.421, [(0.83, 0.026), (0.837, 0.023)], 8, caps=(False, True), flat_caps=True)
    m.box(ink, x, y - 0.421, 0.842, 0.026, 0.015, 0.01)
    m.pipe(steel, [(x, y + v, z) for v, z in (
        (-0.548, 0.827), (-0.548, 1.264), (-0.532, 1.302), (-0.5, 1.315),
        (-0.398, 1.315), (-0.37, 1.294), (-0.37, 1.274),
    )], 0.011, 7)
    m.turn(bronze, x, y - 0.37, [(1.252, 0.033), (1.284, 0.023)], 10, caps=(False, True), flat_caps=True)
    m.turn(corn, x, y - 0.37, [
        (1.138, 0.108), (1.219, 0.075), (1.246, 0.05), (1.256, 0.031),
    ], 14, caps=(False, False))
    m.turn(bronze, x, y - 0.37, [(1.13, 0.109), (1.135, 0.112), (1.141, 0.108)],
           14, caps=(True, False), flat_caps=True)
    m.turn(night_glow, x, y - 0.37, [(1.126, 0.097), (1.131, 0.101)],
           14, caps=(True, False), flat_caps=True)
    m.box(ink, x, y + 0.046, 0.82075, 0.292, 0.336, 0.0145, 0.117)
    m.box(rice, x, y + 0.046, 0.8335, 0.254, 0.319, 0.011, 0.117)
    m.rod(ink, (x + 0.015, y - 0.041, 0.845), (x - 0.031, y + 0.113, 0.845), 0.006, 6)
    u = 1.378 * side
    v = y - 0.161
    m.box(oak, u, v, 0.42, 0.464, 0.476, 0.064)
    puff(m, orchid, u, v, 0.48725, 0.492, 0.511, 0.0705, n=12)
    puff(m, orchid, u - 0.219 * side, v, 0.823, 0.095, 0.506, 0.359, n=12)
    for i in (-1, 1):
        for t in (-1, 1):
            # The inclined tenon fits inside the 24 mm rubber shoe.
            tenon(m, cedar, (u + i * 0.239, v + t * 0.214, 0.018), (u + i * 0.184, v + t * 0.191, 0.421),
                  0.020, 7, 0.026)
            m.turn(ink, u + i * 0.239, v + t * 0.214, [(0, 0.024), (0.029, 0.025)], 7, caps=(False, True))
        tenon(m, cedar, (u + i * 0.217, v - 0.2, 0.18), (u + i * 0.217, v + 0.2, 0.18), 0.012, 6)
        m.rod(oak, (u - 0.193 * side, v + i * 0.188, 0.427), (u - 0.244 * side, v + i * 0.188, 0.854), 0.023, 7)


def room_blinds(m, width):
    m.rod(steel, (-width, 0.393, 2.846), (width, 0.393, 2.846), 0.023, 7)
    for s in (-1, 1):
        rows = []
        # Each vertical fold is linear on either side of the tie.
        for j in (0, 3, 7):
            v = j / 7
            rows.append(
                [
                    (
                        s * (width - (0.207 + 0.372 * abs(v - 0.42)) * i / 16),
                        0.374 + 0.037 * cos(tau * i / 4),
                        0.947 + v * 1.884 + 0.023 * cos(i),
                    )
                    for i in range(17)
                ]
            )
        patch(m, flax, rows)
        m.box(corn, s * (width - 0.102), 0.413, 1.536, 0.309, 0.038, 0.063)
        m.rod(steel, (s * (width - 0.05), 0.19, 2.846), (s * (width - 0.05), 0.395, 2.846), 0.013, 7)


def shared_rooms():
    singles = [[], []]
    twin = []
    for level, z in enumerate(stories):
        for s in (-1, 1):
            for i in range(5):
                style = i + 2 * level + int(s > 0)
                singles[(i + level) % 2].append((13 * s, 10.5 + 5 * i, z, s * pi / 2, style))
            if level:
                for k in (1, 2):
                    if k == 2 and level == 1 and s < 0:
                        continue
                    twin.append((s * k * 5.2, -0.5 if k == 2 else 0, z, 0, level + k + int(s > 0)))
    for idx, locs in enumerate(singles):
        s = 1 if idx == 0 else -1
        m = Bedroom()
        cot(m, 1.603 * s, 0.468, s)
        writing_corner(m, -s, 1.623)
        wardrobe(m, -1.566 * s, 3.802)
        raised_case(m, teak, s * 1.591, 3.817, 0.058, 0.983, 1.303, 0.567)
        m.box(ash, s * 1.591, 3.817, 1.0, 1.321, 0.579, 0.042)
        for h in (0.213, 0.514, 0.815):
            m.box(cedar, s * 1.59, 3.513, h, 1.251, 0.039, 0.277)
            m.box(bronze, s * 1.59, 3.479, h + 0.031, 0.212, 0.043, 0.027)
        m.box(teak, s * 1.591, 3.817, 0.029, 1.202, 0.511, 0.058)
        plant(m, s * 1.954, 3.78, 1.021, 0.423, 8)
        room_blinds(m, 1.241)
        m.box(steel, 0, 2.212, 3.212, 0.94, 0.721, 0.162)
        m.box(nightlight, 0, 2.212, 3.13, 0.906, 0.672, 0.044)
        # Small corkboard beside the bed with race-day mementos.
        b = Mesh()
        message_board(b, 0, 0, 0, 1.145)
        join(m, b, 2.376 * s, 1.829, 1.615, -s * pi / 2)
        m.box(oak, 0.214 * s, 0.541, 0.023, 0.639, 0.415, 0.046)
        raised_case(m, ash, 0.214 * s, 0.541, 0.046, 0.812, 0.713, 0.478)
        m.box(cedar, 0.214 * s, 0.793, 0.421, 0.659, 0.043, 0.728)
        m.box(steel, 0.214 * s, 0.821, 0.53, 0.21, 0.037, 0.036)
        # Three wider folios support the loose reader. The third cover
        # meets it underneath, with all corners outside its pickup region.
        bottom = 0.812
        for j, (top, w, d) in enumerate((
            (0.855, 0.488, 0.278), (0.899, 0.461, 0.267),
            (0.947, 0.44, 0.252), (0.987, 0.287, 0.203),
        )):
            m.box(prints[j + idx], 0.189 * s, 0.57, (top + bottom) / 2, w, d, top - bottom, 0.125 * j)
            bottom = top
        if idx:
            # Stand on its own feet beside the drawer unit, clear of the curtain.
            mark = len(m.v)
            # An easel with an original small layered landscape.
            m.box(cedar, -0.628, 0.408, 1.281, 0.735, 0.056, 0.543)
            m.box(corn, -0.628, 0.442, 1.281, 0.666, 0.029, 0.484)
            m.polygon(leaf, [(-0.958, 1.043), (-0.309, 1.043), (-0.643, 1.356)], 0.469, 0.016)
            m.rod(citrus, (-0.457, 0.445, 1.411), (-0.457, 0.466, 1.411), 0.046)
            for side in (-1, 1):
                m.rod(
                    cedar, (-0.624 + side * 0.297, 0.721, 0.021), (-0.624 + side * 0.174, 0.435, 1.134), 0.025, 8
                )
            m.box(ash, -0.628, 0.444, 1.002, 0.782, 0.113, 0.032)
            m.rod(cedar, (-0.628, 0.241, 0.02), (-0.628, 0.41, 1.19), 0.023, 7)
            m.turn(ink, -0.628, 0.241, [(0, 0.03), (0.036, 0.028)], 7, flat_caps=True)
            m.v[mark:] = [(x + 1.149, y + 0.228, z) for x, y, z in m.v[mark:]]
            for side in (-1, 1):
                m.turn(ink, 0.525 + 0.297 * side, 0.949, [(0, 0.029), (0.039, 0.025)], 7)
        else:
            plant(m, -0.604, 0.578, 0, 0.855, 12)
            puff(m, celery, -0.267, 1.852, 0.222, 0.561, 0.563, 0.444, n=12)
        place_many(m, "Single   /   " + ("Art" if idx else "Botany"), locs)
    m = Bedroom()
    for s in (-1, 1):
        cot(m, 1.681 * s, 0.417, s)
        start = len(m.v)
        writing_corner(m, s, 3.496)
        m.v[start:] = [(x - s * 0.094, y, z) for x, y, z in m.v[start:]]
        start = len(m.v)
        wardrobe(m, s * 1.532, 5.083)
        m.v[start:] = [(s * 1.532 + (x - s * 1.532) * 0.886, y, z) for x, y, z in m.v[start:]]
        puff(m, celery, s * 0.594, 2.17, 0.21775, 0.547, 0.552, 0.4355, n=12)
        raised_case(m, cedar, s * 0.708, 0.56, 0.046, 0.785, 0.682, 0.541)
        m.box(oak, s * 0.708, 0.56, 0.023, 0.639, 0.505, 0.046)
        m.box(ash, s * 0.708, 0.56, 0.806, 0.704, 0.579, 0.045)
        for j in range(3):
            m.box(teak, s * 0.708, 0.842, 0.172 + 0.234 * j, 0.654, 0.037, 0.212)
            m.rounded(steel, s * 0.737, 0.878, 0.214 + 0.234 * j, 0.193, 0.04, 0.018, 0.017, 0, 2)
        m.turn(steel, s * 0.757, 0.591, [(0.827, 0.109), (0.858, 0.103), (0.882, 0.021), (1.124, 0.011)], 10)
        m.turn(night_glow, s * 0.757, 0.591, [(1.063, 0.127), (1.131, 0.068), (1.161, 0.027)], 10)
    room_blinds(m, 1.059)
    m.box(steel, 0, 2.672, 3.208, 0.86, 0.752, 0.164)
    m.box(nightlight, 0, 2.672, 3.122, 0.821, 0.719, 0.064)
    m.box(rice, 0, 0.565, 0.406, 0.673, 0.559, 0.812)
    m.box(bluepaint, 0.181, 0.838, 0.706, 0.23, 0.022, 0.061)
    plant(m, 0, 0.522, 0.812, 0.314, 9)
    place_many(m, "Twin   /   gallery rooms", twin)
    at_house('Single task light', 10.866, 10.5, 7.028, 83, 1.208)
