"""Dining furniture, kitchen glassware and garden window booths."""

from math import cos, pi, sin, tau

from craft import Mesh, gold, instance, iron, lamp, oak, teak
from dining import commons
from dining.settings import (
    ash,
    bbq,
    bronze,
    china,
    cream,
    enamel,
    green,
    greens,
    japan,
    lacquer,
    leather,
    linen,
    opal,
    oriels,
    parsley,
    piping,
    rng,
    rose,
    silver,
    soft,
    squash,
    timber,
    west,
)
from dining.trays import serve
from joinery import Form
from teaching.rooms import blonde, paper

chairs = {}
FEET = [(s, t) for s in (-1, 1) for t in (-1, 1)]


def bent_chair(group, m, pos, a):
    name = "Ash chair   /   buttoned velvet"
    if m in chairs:
        return instance(chairs[m], name, pos, a, group)
    g = Form()
    for s, t in FEET:
        x, y = 0.205 * s, 0.216 * t
        g.rod(oak, (x, y, 0.012), (0.177 * s, 0.171 * t, 0.439), 0.018, 8, 0.03)
        g.turn(enamel, x, y, [(0, 0.015), (0.002, 0.018), (0.021, 0.02)], 8, flat_caps=True)
        g.turn(bronze, x, y, [(0.021, 0.02), (0.034, 0.02)], 8, flat_caps=True)
    for s in (-1, 1):
        g.rod(teak, (0.195 * s, -0.199, 0.185), (0.195 * s, 0.196, 0.185), 0.014, 8)
        g.box(oak, 0.179 * s, 0, 0.398, 0.041, 0.383, 0.069)
        g.box(oak, 0, 0.176 * s, 0.398, 0.361, 0.036, 0.069)
        g.rod(oak, (0.179 * s, 0.162, 0.422), (0.194 * s, 0.228, 0.91), 0.027, 8, 0.024, flat_caps=True)
    g.rod(teak, (-0.196, 0, 0.181), (0.196, 0, 0.181), 0.014, 8)
    soft(g, oak, 0, -0.017, 0.437, 0.431, 0.053, [(0.414, 0.009), (0.429, 0), (0.447, 0), (0.45, 0.008)])
    soft(
        g,
        m,
        0,
        -0.021,
        0.43,
        0.419,
        0.055,
        [(0.444, 0.016), (0.457, 0.003), (0.481, 0), (0.495, 0.009), (0.506, 0.037)],
    )
    soft(g, piping, 0, -0.021, 0.433, 0.422, 0.055, [(0.477, 0.002), (0.482, 0), (0.484, 0.002)])
    bend = commons.curved_back
    bend(g, teak, 0.757, 0.306, 0.458, -0.197, 0.041)
    bend(g, m, 0.759, 0.239, 0.44, -0.203, 0.04)
    for h in (0.676, 0.842):
        bend(g, piping, h, 0.006, 0.419, -0.203, 0.005)
    for x in (-0.083, 0, 0.083):
        g.ell(m, x, 0.213 - x * x, 0.76, 0.009, 0.006, 0.009, 8)
    chairs[m] = g.finish(name, group, pos, a)


cruets = None


def glassware(group, pos, a=0):
    global cruets
    name = "Bottle, pepper mill and linen"
    if cruets:
        return instance(cruets, name, pos, a, group)
    g = Form()
    soft(g, oak, 0, 0, 0.238, 0.135, 0.023, [(0, 0.005), (0.005, 0), (0.016, 0), (0.017, 0.003)], 2)
    commons.napkins(g, ash, -0.051, 0.009, 0.017, 0.08)
    open_ends = (False, False)
    for x, y, m in ((0.03, -0.02, china), (0.082, -0.02, teak)):
        g.turn(m, x, y, [(0.017, 0.022), (0.022, 0.024), (0.032, 0.024), (0.064, 0.016),
                         (0.087, 0.022), (0.093, 0.017)], 12, caps=(True, False), flat_caps=True)
        g.turn(silver, x, y, [(0.093, 0.017), (0.096, 0.021), (0.099, 0.021), (0.1, 0.014)],
               12, caps=open_ends)
        g.turn(m, x, y, [(0.1, 0.014), (0.108, 0.018), (0.117, 0.019), (0.13, 0.014), (0.135, 0.005)],
               12, caps=open_ends)
        g.turn(gold, x, y, [(0.135, 0.005), (0.138, 0.006), (0.14, 0.005)], 12, flat_caps=True, caps=(False, True))
    # The label itself forms the middle wall of the sauce bottle.
    x, y = 0.048, 0.031
    g.turn(japan, x, y, [(0.017, 0.023), (0.021, 0.025), (0.032, 0.025)], 14, caps=(True, False), flat_caps=True)
    for h in (0.033, 0.076):
        g.turn(gold, x, y, [(h - 0.001, 0.025), (h + 0.001, 0.025)], 14, caps=open_ends)
    g.turn(cream, x, y, [(0.034, 0.025), (0.075, 0.025)], 14, caps=open_ends)
    g.turn(japan, x, y, [(0.077, 0.025), (0.092, 0.023), (0.107, 0.014), (0.13, 0.013)], 14, caps=open_ends)
    g.turn(lacquer, x, y, [(0.13, 0.013), (0.132, 0.015), (0.141, 0.015), (0.153, 0.009)],
           14, flat_caps=True, caps=(False, True))
    g.rod(lacquer, (x, y, 0.144), (0.078, y, 0.15), 0.006, 8, 0.004, flat_caps=True)
    cruets = g.finish(name, group, pos, a)


def west_meals():
    g = Mesh()
    for s in (-1, 1):
        x = s * 1.482
        for t in (-1, 1):
            g.rod(oak, (x, 0.373 * t, 0.047), (x, 0.32 * t, 0.665), 0.045, 8, 0.063)
            g.turn(enamel, x, 0.373 * t, [(0, 0.046), (0.028, 0.044)], 12)
            g.turn(bronze, x, 0.373 * t, [(0.024, 0.047), (0.063, 0.046)], 12)
            if s == 1:
                g.box(teak, 0, 0.32 * t, 0.66, 2.98, 0.05, 0.105)
        g.box(oak, x, 0, 0.637, 0.093, 0.72, 0.164)
        g.box(oak, x, 0, 0.123, 0.073, 0.791, 0.086)
    g.box(teak, 0, 0, 0.133, 2.96, 0.055, 0.082)
    soft(g, teak, 0, 0, 3.332, 1.04, 0.09, [(0.68, 0.044), (0.693, 0.026), (0.705, 0), (0.738, 0), (0.741, 0.003)])
    soft(g, bronze, 0, 0, 3.334, 1.042, 0.09, [(0.719, 0), (0.724, 0)])
    soft(g, blonde, 0, 0, 3.34, 1.05, 0.09, [(0.74, 0.002), (0.758, 0), (0.768, 0.004), (0.773, 0.014)])
    # Inlaid ends and two piece runner under the condiments.
    for sign in (-1, 1):
        g.box(timber, 1.522 * sign, 0, 0.7731, 0.024, 1, 0.001)
        g.box(cream, 1.553 * sign, 0, 0.7731, 0.009, 1, 0.001)
    soft(g, linen, 0, 0, 2.964, 0.183, 0.025, [(0.773, 0), (0.775, 0.001)])
    for s in (-1, 1):
        g.box(paper, 0, s * 0.079, 0.775, 2.91, 0.004, 0.0006)
    table = None
    name = "Garden refectory   /   eight places"
    for j in range(7):
        y = 53.11 + j * 3.77
        for sign in (-1, 1):
            x = -51 + sign * 2.28
            if table:
                instance(table, name, (x, y, 0.12))
            else:
                table = g.finish(name, west, (x, y, 0.12))
            for s in (-1, 1):
                glassware(west, (x + 0.79 * s, y, 0.895), pi if s > 0 else 0)
                for i, xx in enumerate((-1.145, -0.38, 0.38, 1.145)):
                    jitter = rng.uniform(-0.053, 0.053)
                    bent_chair(
                        west,
                        green,
                        (x + xx + jitter, y + s * rng.uniform(0.728, 0.827), 0.12),
                        jitter * 1.5 + (pi if s < 0 else 0),
                    )
                    if (j * 2 + s + sign + i * 3) % 7 < 2 or (j == 6 and s < 0 and sign < 0):
                        serve(
                            (i + j + 1 + sign) % 3, (x + xx, y + 0.325 * s, 0.893), jitter + (pi if s > 0 else 0)
                        )


def vase(g, x, y, z, h=1):
    g.turn(
        linen,
        x,
        y,
        [
            (z + h * dz, h * r)
            for dz, r in (
                (0, 0.053),
                (0.007, 0.067),
                (0.064, 0.092),
                (0.124, 0.078),
                (0.179, 0.036),
                (0.201, 0.044),
                (0.213, 0.038),
                (0.209, 0.029),
                (0.169, 0.025),
            )
        ],
    )
    for i in range(11):
        a = tau * i / 11
        r = h * rng.uniform(0.041, 0.183)
        u = x + r * cos(a)
        v = y + r * sin(a)
        b = z + h * rng.uniform(0.285, 0.448)
        g.rod(parsley, (x, y, z + 0.174 * h), (u, v, b), 0.0023 * h, 6)
        if i % 3 == 0:
            for p in range(5):
                t = p * tau / 5
                g.ell(
                    rose if i % 2 else china,
                    u + 0.016 * h * cos(t),
                    v + 0.016 * h * sin(t),
                    b,
                    0.014 * h,
                    0.014 * h,
                    0.014 * h,
                    7,
                )
            g.ell(squash, u, v, b + 0.009 * h, 0.011 * h, 0.011 * h, 0.009 * h, 7)
        else:
            g.add(
                greens if i % 2 else parsley,
                [
                    (x, y, z + 0.21 * h),
                    (u - 0.026 * h * sin(a), v + 0.026 * h * cos(a), b),
                    (u + 0.067 * h * cos(a), v + 0.067 * h * sin(a), b + 0.019 * h),
                    (u + 0.026 * h * sin(a), v - 0.026 * h * cos(a), b),
                    (u, v, b + 0.027 * h),
                ],
                [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)],
            )


def booth(m):
    g = Mesh()
    # This booth faces -Y. Upholstery is channelled over an oak plinth.
    soft(g, bbq, 0, 0.766, 1.594, 0.53, 0.05, [(-0.001, 0.023), (0.046, 0), (0.36, 0)])
    soft(g, teak, 0, 0.752, 1.704, 0.627, 0.06, [(0.323, 0.031), (0.348, 0), (0.384, 0)])
    soft(g, oak, 0, 1.013, 1.687, 0.115, 0.054, [(0.258, 0.017), (0.961, 0), (0.976, 0.009)])
    for i in range(8):
        x = (i - 3.5) * 0.203
        soft(
            g,
            m,
            x,
            0.923,
            0.201,
            0.14,
            0.051,
            [
                (0.372, 0.011), (0.428, 0.001), (0.882, 0), (0.904, 0.003),
                (0.921, 0.011), (0.934, 0.026), (0.939, 0.042),
            ],
        )
        g.ell(piping, x, 0.853, 0.727, 0.011, 0.006, 0.011, 7)
    for s in (-1, 1):
        soft(
            g,
            m,
            s * 0.409,
            0.663,
            0.816,
            0.482,
            0.046,
            [(0.379, 0.014), (0.395, 0.005), (0.449, 0), (0.479, 0.012), (0.491, 0.031)],
        )
        soft(g, piping, s * 0.409, 0.663, 0.818, 0.484, 0.046, [(0.447, 0.001), (0.452, 0)])
        g.turn(
            enamel,
            s * 0.471,
            0,
            [(-0.001, 0.208), (0.02, 0.217), (0.052, 0.096), (0.095, 0.032), (0.642, 0.038), (0.703, 0.166)],
            flat_caps=True,
        )
        g.turn(bronze, s * 0.471, 0, [(0.068, 0.064), (0.087, 0.04), (0.115, 0.04)])
    soft(g, teak, 0, 0, 1.438, 0.755, 0.077, [(0.686, 0.023), (0.707, 0.009), (0.736, 0)])
    soft(g, blonde, 0, 0, 1.44, 0.757, 0.077, [(0.735, 0), (0.767, 0), (0.773, 0.008)])
    vase(g, 0, 0, 0.773, 0.64)
    g.rod(iron, (0, 0, 2.774), (0, 0, 3.896), 0.013)
    g.turn(bronze, 0, 0, [(2.692, 0.218), (2.727, 0.218), (2.845, 0.085), (2.921, 0.04)])
    g.ell(opal, 0, 0, 2.704, 0.19, 0.19, 0.138)
    return g


def window_seats():
    shelf = None
    for side in (-1, 1):
        seat = leather if side > 0 else green
        inlay = Mesh()
        original = None
        for j in range(7):
            t = (j + 0.5) * pi / 7 + (pi if side > 0 else 0)
            a = t + pi

            def pos(u, v, z, a=a, side=side):
                return (45 * side + u * cos(a) - v * sin(a), 74.5 + u * sin(a) + v * cos(a), 0.12 + z)

            if j in (1, 3, 5):
                name = "Salon   /   four-seat window booth"
                if original:
                    instance(original, name, pos(0, 3.79, 0), a)
                else:
                    original = booth(seat).finish(name, oriels, pos(0, 3.79, 0), a)
                lamp(
                    "Salon   /   opal pendant",
                    oriels,
                    pos(0, 3.79, 2.489),
                    26,
                    52,
                    (1, 0.841, 0.677),
                    0.93,
                    "AREA",
                )
                for s in (-1, 1):
                    angle = a + pi + 0.076 * s
                    chair = pos(0.349 * s, 3.146, 0)
                    bent_chair(oriels, seat, chair, angle)
                    # The bays are tiled 1 mm below the timber refectory.
                    # Set scuff plates in the floor, clear of the moving chairs.
                    for sx, sy in FEET:
                        u, v = 0.205 * sx, 0.216 * sy
                        x = chair[0] - 45 * side + u * cos(angle) - v * sin(angle)
                        y = chair[1] - 74.5 + u * sin(angle) + v * cos(angle)
                        inlay.turn(bronze, x, y, [(0.119, 0.024), (0.12, 0.023)], 10, flat_caps=True)
                    serve((j + s) % 3, pos(0.35 * s, 3.79 + 0.19 * s, 0.773), a + (pi if s > 0 else 0), 0.88)
            elif j != 2:
                name = "Salon   /   camellias by the window"
                if shelf:
                    instance(shelf, name, pos(0, 4.991, 0), a)
                else:
                    g = Mesh()
                    g.box(teak, 0, 0, 0.891, 1.796, 0.42, 0.067)
                    for sx in (-0.701, 0.701):
                        g.rod(bronze, (sx, 0.115, 0.5), (sx, -0.134, 0.875), 0.019, 8)
                    vase(g, 0, -0.026, 0.925, 1.51)
                    shelf = g.finish(name, oriels, pos(0, 4.991, 0), a, 0.004)
        g = inlay

        # Inlaid semicircular band borders a clear central aisle.
        # Two continuous arcs with tapered marquetry lozenges between them.
        for r, w, m in ((2.218, 0.012, bronze), (2.245, 0.02, oak), (2.358, 0.013, bronze)):
            vertices = []
            faces = []
            for i in range(97):
                a = pi * i / 96
                for d in (r - w, r + w):
                    vertices.append((-d * side * sin(a), -d * cos(a), 0.1215))
                if i:
                    q = i * 2
                    face = (q - 2, q - 1, q + 1, q)
                    faces.append(face if side > 0 else face[::-1])
            g.add(m, vertices, faces)
        for i in range(36):
            a = pi * (i + 0.5) / 36
            v = [
                (-r * side * sin(t), -r * cos(t), 0.1215)
                for r, t in ((2.305, a - 0.03), (2.34, a), (2.305, a + 0.03), (2.27, a))
            ]
            g.add(oak if i % 3 else bronze, v, [(0, 1, 2, 3) if side > 0 else (3, 2, 1, 0)])
        g.finish("Salon   /   inlaid border", oriels, (45 * side, 74.5, 0))
