"""An ornamental pond and teaching glasshouse off the avenue, plus connecting walks."""

from math import cos, pi, sin, sqrt, tau
from random import Random

from craft import (
    brick,
    bulb,
    glazing,
    gold,
    iron,
    lamp,
    mat,
    paving,
    shade,
    teak,
    tile,
)
from grounds.wayfinding import asphalt, bench, bin_pair, pale
from joinery import arc_rect, brass, ink, paper
from school_clubs.societies import paper_set
from teaching.atelier import (
    Detail,
    Site,
    aqua,
    birch,
    biscuit,
    bright,
    canvas,
    close,
    fern,
    honey,
    lemon,
    lilac,
    mint,
    pearl,
    pecan,
    rose,
    spruce,
    stool,
    terracotta,
    trestle,
    vellum,
    zinc,
)

garden = globals()["sources"]["garden"]
grounds = globals()["sources"]["districts"]["grounds"]
court = globals()["sources"]["court"]
tree = garden["tree"]
rand = Random(12467)
DISTRICT_VIEWS = []
DISTRICT_REFS = {"garden-passage": "academy/outdoors/behind-building/behind-building-day.png"}

pool = mat("Lily pond • deep green", "184747", 0.12, 0.23, grain=4.3, other="307e77", bump=0.006, floor=True)
pool.node_tree.nodes["Principled BSDF"].inputs["Coat Weight"].default_value = 0.74
rock = mat("Lily pond • tufa", "958d77", 0.866, grain=9, other="51514a", bump=0.044)
basalt = mat("Lily pond • basalt", "4a4a47", 0.913, grain=18, other="8b8775", bump=0.028)
clover = mat("Summer • leafy greens", "5d8d23", 0.76, grain=12, other="96aa35", bump=0.003)
saffron = mat("Summer • tiger lily", "df6129", 0.617)
pondleaf = mat("Summer • new leaves", "6d9823", 0.482, grain=31, other="558730", bump=0.003)
pink = mat("Summer • rose", "f4a2ba", 0.525)
iris = mat("Summer • iris", "6938af", 0.651)
centers = mat("Summer • sweet pollen", "f8b63b", 0.613)
earth = mat("Potager • peat", "513025", 0.88, grain=57, other="7c5332", bump=0.017)
grass = mat("Summer • tall grasses", "8fad39", 0.72)
petals = [pink, saffron, rose, pearl, iris, lilac]
timber = mat("Boardwalk • cedar", "996140", 0.572, grain=15, other="c48950", bump=0.003)
blueglass = glazing("Palm house • blown glass", "699987", 0.882)
frame = mat("Palm house • verdigris", "286355", 0.347, 0.26, grain=8, other="3d7966", bump=0.003)


def leaf(g, m, p, a, d, h, w, bend=0.1):
    verts = []
    for i in range(7):
        t = i / 6
        x = d * t
        u = w * (0.034 + sin(pi * t) ** 0.68)
        z = h * t + bend * sin(pi * t)
        for s in [-1, 0, 1]:
            verts.append(
                (
                    p[0] + x * cos(a) - s * u * sin(a),
                    p[1] + x * sin(a) + s * u * cos(a),
                    p[2] + z + abs(s) * u * 0.419,
                )
            )
    g.add(m, verts, [(i, i + 3, i + 4, i + 1) for i in range(18) if i % 3 != 2], True)


def flower(g, petal, p, s=1, num=8, lotus=False):
    for i in range(num):
        a = i * 2.4 if lotus else i * tau / num
        t = i / num
        leaf(
            g,
            petal,
            p,
            a,
            s * 0.054 * (1 - 0.61 * t if lotus else 1),
            s * (0.037 + 0.061 * t if lotus else 0.014),
            s * 0.019,
            -0.009 * s,
        )
    g.ell(centers, *p, 0.018 * s, 0.018 * s, 0.012 * s, 6)


def pot(n):
    g = Detail()
    m = [terracotta, biscuit, birch, terracotta, canvas, terracotta][n]
    g.turn(
        m,
        0,
        0,
        [
            (0.002, 0.11),
            (0.026, 0.117),
            (0.213, 0.161),
            (0.217, 0.172),
            (0.257, 0.174),
            (0.261, 0.151),
            (0.219, 0.146),
        ],
        16,
    )
    g.turn(earth, 0, 0, [(0.232, 0.146), (0.24, 0.147)], 16)
    # Horticulture labels stand in the compost on slim enamel picks.
    g.rod(birch, (-0.061, -0.105, 0.232), (-0.061, -0.127, 0.445), 0.004, 6)
    g.face(pearl, -0.061, -0.129, 0.438, 0.162, 0.057, 0.006, 0.008)
    g.sign(
        spruce,
        ("HOSTA", "AGAVE", "ALOE", "VIOLA", "COSMOS", "DIANTHUS")[n],
        -0.061,
        -0.134,
        0.438,
        0.133,
        0.022,
    )
    if n < 3:
        for i in range(22):
            a = i * 2.399
            u = i / 22
            leaf(
                g,
                (clover, fern, mint)[i % 3],
                (0.021 * cos(a), 0.021 * sin(a), 0.24),
                a,
                0.261 - 0.214 * u,
                -0.034 + 0.304 * u,
                0.04,
                0.13,
            )
    else:
        for i in range(6):
            a = i * 2.399
            x, y = 0.14 * cos(a), 0.14 * sin(a)
            z = 0.56 + 0.137 * cos(2 * i + n)
            g.rod(fern, (x * 0.43, y * 0.43, 0.228), (x, y, z), 0.006, 5)
            flower(g, petals[n], (x, y, z), 1.239 if n == 4 else 1.46, n + 2)
            for s in [-1, 1]:
                leaf(g, fern, (x * 0.73, y * 0.73, 0.339), a + s * 1.16, 0.167, 0.111, 0.045, 0.035)
    return g


def spray(n):
    g = Detail()
    r = Random(451 + n)
    for j in range(21):
        x, y = r.uniform(-0.549, 0.549), r.uniform(-0.28, 0.28)
        a = r.uniform(0, tau)
        z = r.uniform(0.186, 0.399)
        g.rod(fern, (x, y, 0), (x, y, z), 0.004, 4)
        for t in range(4):
            leaf(
                g,
                [grass, fern, clover, fern][t],
                (x, y, 0.037),
                a + t * 1.57,
                0.169,
                0.097 + 0.078 * sin(t + z),
                0.042,
                0.094,
            )
        flower(g, petals[n], (x, y, z), 0.821 + 0.34 * r.random(), 6)
    return g


def splash(n):
    g = Detail()
    r = Random(n)
    for i in range(26):
        a = 2.4 * i
        x, y = r.uniform(-0.32, 0.32), r.uniform(-0.18, 0.18)
        z = 0.462 + r.random() * 0.377
        leaf(g, (clover, fern, grass)[i % 3], (x, y, 0), a, 0.202, z, 0.031, 0.088)
        if i % 7 == 0:
            g.rod(fern, (x, y, 0), (x, y, z + 0.133), 0.009, 6)
            g.turn(pecan, x, y, [(z - 0.036, 0.019), (z + 0.174, 0.026), (z + 0.196, 0.015)], 7)
    return g


def pads(n):
    g = Detail()
    for j in range(9):
        x = 0.852 * cos(2.4 * j) * sqrt(j / 9)
        y = 0.741 * sin(2.4 * j) * sqrt(j / 9)
        z = 0.007 + j * 0.001
        r = 0.204 + 0.052 * sin(n * 8 + j * 5)
        pts = [(x, y, z)]
        for i in range(29):
            a = i * 0.214 + j
            pts.append((x + r * cos(a), y + r * sin(a), z + 0.009 + 0.004 * cos(a * 7)))
        g.add([fern, pondleaf, clover][(j + n) % 3], pts, [(0, i, i + 1) for i in range(1, 29)], True)
        if (j + n) % 3 == 0:
            flower(g, [pink, pale, pink][n], (x, y, z + 0.01), 1.924, 19, True)
    return g


def stone(j):
    g = Detail()
    g.ell(rock if j % 2 else basalt, 0, 0, 0.059, 0.508, 0.332, 0.31, 9)
    r = Random(j)
    g.transform(
        0,
        lambda x, y, z: (
            x + r.uniform(-0.044, 0.044),
            y + r.uniform(-0.038, 0.038),
            z + r.uniform(-0.049, 0.049),
        ),
    )
    return g


def flare(y):
    """Ease from the crown to the fourth bay to meet the diagonal paths at the bridgeheads."""
    return 0.704 * sin(min(1, abs(y) / 4.916) * pi / 2) ** 2


def bridge():
    g = Detail()

    def rise(y):
        return 0.148 + 0.614 * (1 - (y / 6.32) ** 2)

    for j in range(63):
        y = 0.199 * (j - 31)
        z = rise(y)
        # A single chamfer meets the original 4 mm inset on both faces.
        # Wider bevels lose support rays near the seams at Y 30.5 and 31.5.
        g.skin(timber if j % 3 else honey, [
            [(a, y + b, z + h) for a, b in arc_rect(2.821 + 2 * flare(y) - 2 * t, 0.196 - 2 * t, 0.011 - t, 2)]
            for h, t in ((-0.092, 0.004), (-0.088, 0), (-0.004, 0), (0, 0.004))
        ], smooth=False)
        for s in [-1, 1]:
            g.turn(iron, s * (1.094 + flare(y)), y, [(z, 0.016), (z + 0.002, 0.016), (z + 0.004, 0.011)], 8, flat_caps=True)
    for s in [-1, 1]:
        # A continuous inner fascia presents a broad sliding face instead
        # of a series of isolated post corners. Maintain the cross-braces.
        stations = [j * 1.229 for j in range(-5, 6)]
        rings = []
        for y in stations:
            rings.append([
                (s * (1.287 + flare(y)) + dx, y, rise(y) + z)
                for dx, z in ((-0.095, 0.681), (0.095, 0.681), (0.095, 0.849),
                              (0.086, 0.86), (-0.086, 0.86), (-0.095, 0.849))
            ][::-1])
        g.skin(teak, rings, smooth=False)
        for d, m, r in [
            (-0.171, pecan, 0.12),
            (0.252, teak, 0.046),
            (0.84, teak, 0.049),
            (1.033, honey, 0.077),
        ]:
            g.pipe(m, [(s * (1.287 + flare(y)), y, rise(y) + d) for y in [0.2 * i for i in range(-31, 32)]], r, 9)
        for y in stations:
            x = s * (1.287 + flare(y))
            z = rise(y)
            # Socket the post inside the gilded cap, below the round finial.
            # Preserve the full-width structural post. Small chamfers on the
            # shaft can take a face below the collision area threshold.
            g.box(pecan, x, y, 0.5 * (z + 1.071), 0.132, 0.164, z + 1.167)
            # A gilt skirt protects the end grain at deck level. Its
            # inner face stays behind the inset line of the handrail.
            g.skin(gold, [
                [(x + a, y + b, z + h) for a, b in arc_rect(w, w + 0.027, 0.016, 1)]
                for h, w in ((-0.008, 0.169), (0.018, 0.169), (0.031, 0.149),
                             (0.108, 0.149), (0.121, 0.138))
            ], smooth=False)
            g.rod(iron, (x, y, z + 0.073), (x - s * 0.082, y, z + 0.073), 0.013, 6, flat_caps=True)
            g.rounded(gold, x, y, z + 1.124, 0.183, 0.199, 0.057, 0.015, 0.006, 2)
            g.turn(
                iron, x, y,
                [(z + h, r) for h, r in (
                    (1.152, 0.082), (1.161, 0.091), (1.174, 0.089),
                    (1.202, 0.063), (1.231, 0.037), (1.241, 0.021),
                )],
                12, flat_caps=True,
            )
            if abs(y) < 6:
                k = len(g.v)
                for t in [-1, 1]:
                    g.rod(
                        timber,
                        (0, 0.041, z + 0.544 + t * 0.317),
                        (s * (flare(y + 1.166) - flare(y)), 1.166, rise(y + 1.166) + 0.544 - t * 0.317),
                        0.024,
                        6,
                    )
                g.spin(k, x, y, 0, 0)
    return g


def pond():
    r = Site(grounds, "East walks   /   water lilies", (44.33, 25.633, 0))

    def edge(t):
        u = 1 + 0.036 * sin(t * 3) - 0.069 * cos(t * 5) + 0.029 * sin(7 * t)
        return 13.99 * cos(t) * u, 5.248 * sin(t) * u

    g = Detail()
    pts = [edge(tau * i / 180) for i in range(180)]
    g.add(
        pool,
        [(x, y, 0.142) for x, y in pts] + [(0, 0, 0.142)],
        [(180, i, (i + 1) % 180) for i in range(180)],
    )
    g.add(
        basalt,
        [(x, y, z) for x, y in pts for z in [0, 0.147]],
        [(2 * i, 2 * i + 1, (2 * i + 3) % 360, (2 * i + 2) % 360) for i in range(180)],
    )
    r.place("Sunken garden   /   reflecting pool", g)
    for i in range(113):
        t = i * tau / 113
        x, y = edge(t)
        if abs(x) < 1.452:
            continue
        a = rand.uniform(0.84, 1.346)
        r.place(
            "Rock garden",
            lambda i=i: stone(i % 8),
            x,
            y,
            0.012,
            rand.uniform(-0.34, 0.341),
            key=("tufa", i % 8),
        ).scale = (a, a, a * rand.uniform(0.66, 1.381))
        if i % 4 == 0:
            r.place(
                "Rushes and bulrushes",
                lambda i=i: splash(i % 3),
                x * 0.92,
                y * 0.911,
                0.015,
                t,
                key=("reeds", i % 3),
            )
    r.place("Cambered cedar footbridge", bridge)
    for j, (x, y) in enumerate(
        [
            (-9, 1),
            (-8, -2.166),
            (-6, -3),
            (-7, 2.449),
            (-3, 2.94),
            (3.341, 2.55),
            (2.614, 1.2),
            (4.423, 1.467),
            (5.13, 2.511),
            (6.59, 2.449),
            (7.0, -2),
            (8.487, -2.53),
            (11.191, 0),
        ]
    ):
        n = j % 3
        r.place("Lotus and water lilies", lambda n=n: pads(n), x, y, 0.144, 2.4 * j, key=("lily", n))
    g = Detail()
    for s in [-1, 1]:
        g.box(asphalt, 0, s * 6.688, 0.027, 5.05, 1.097, 0.064)
        # Splay the sides as well as the centre of the abutment, from the
        # last cedar plank to the path. A 700 mm run keeps the four side
        # wedges above the 0.15 m² collision threshold, clear of the lights.
        g.add(
            shade,
            [
                (s * x, s * y, z)
                for x, y, z in (
                    (-2.08, 6.26, 0.176), (2.08, 6.26, 0.176),
                    (2.08, 6.96, 0.059), (-2.08, 6.96, 0.059),
                    (-2.51, 6.26, 0.059), (2.51, 6.26, 0.059),
                )
            ],
            [(0, 1, 2, 3), (4, 0, 3), (1, 5, 2), (4, 5, 1, 0)],
        )
        for x in [-5.88, 6.733]:
            r.place("Waterside seat", bench, x, s * 6.541, 0.024, 0 if s > 0 else pi, key="cedar-bench")
        # Clear the diagonal approach between the end post and lantern.
        for x in [-2.66, 2.66]:
            y = s * 6.364
            g.turn(iron, x, y, [(0, 0.132), (0.161, 0.106), (0.739, 0.071), (0.784, 0.133)], 10)
            g.turn(bulb, x, y, [(0.781, 0.121), (1.103, 0.154)], 8)
            g.turn(iron, x, y, [(1.087, 0.181), (1.116, 0.212), (1.215, 0.086), (1.237, 0.065)], 8)
            lamp("Lily pond   /   path", r.coll, r.point(x, y, 0.987), 0, 49, (1, 0.711, 0.446), 0.31)
    r.place("Bridgehead   /   lanterns", g)
    for j in range(9):
        t = tau * j / 9
        x, y = edge(t)
        if abs(x) < 2.184:
            continue
        n = (j + 1) % 6
        r.place(
            "Iris border",
            lambda n=n: spray(n),
            x * 1.06,
            y * 1.126,
            0.014,
            cos(t) * 0.32,
            key=("flower-strip", n),
        )
    DISTRICT_VIEWS.extend(
        [
            r.view("pier", "Water lily bridge", (11.09, -3.963, 1.188), (-0.917, 1.08, 0.936), 28),
            r.view("lilies", "On the water", (5.161, -0.827, 0.651), (3.497, 1.543, 0.151), 46),
            r.view("bridge", "Crossing the garden", (0.227, -7.177, 1.678), (0.485, 1.349, 1.09), 23),
        ]
    )


def palm(n):
    g = Detail()
    q = Random(229 + n)
    g.turn(
        terracotta,
        0,
        0,
        [(0.054, 0.284), (0.143, 0.313), (0.6, 0.392), (0.624, 0.413), (0.662, 0.416), (0.666, 0.392)],
        19,
    )
    g.turn(earth, 0, 0, [(0.636, 0.363), (0.65, 0.374)], 19)
    for j in range(15):
        a = j * 2.399
        h = q.uniform(1.75, 2.217) - j * 0.056
        d = q.uniform(0.37, 0.762)
        k = len(g.v)
        pts = [
            (0.389 * d * t + 0.941 * d * t * t, 0, 0.639 + h * (t + 0.29 * sin(pi * t)) - 0.262 * t**4)
            for i in range(16)
            for t in [i / 15]
        ]
        g.pipe(fern, pts, 0.011, 6)
        for i in range(9):
            x, y, z = pts[i + 6]
            for s in [-1, 1]:
                u = (i + 0.5) / 9
                w = 0.124 + 0.314 * sin(pi * (u + 0.036))
                leaf(
                    g,
                    fern if j % 3 == 1 else clover,
                    (x, y, z),
                    s * (1.069 - u * 0.578),
                    w,
                    -u * 0.232 - 0.068,
                    0.055,
                    0.099,
                )
        g.spin(k, 0, 0, 0, a)
    return g


def can():
    g = Detail()
    g.turn(
        frame,
        0,
        0,
        [(0, 0.139), (0.016, 0.148), (0.241, 0.148), (0.254, 0.146), (0.264, 0.096), (0.239, 0.093)],
        24,
    )
    g.turn(iron, 0, 0, [(0.24, 0.087), (0.246, 0.088)], 22)
    for z in [0.027, 0.222]:
        g.turn(brass, 0, 0, [(z, 0.149), (z + 0.009, 0.149)], 24)
    g.pipe(frame, [(0.127, 0, 0.066), (0.22, 0, 0.102), (0.418, 0, 0.337)], 0.026, 8)
    g.pipe(
        frame,
        [(0.091 * cos(a), 0, 0.239 + 0.134 * sin(a)) for i in range(17) for a in [pi * i / 16]],
        0.014,
        7,
    )
    g.pipe(
        frame,
        [(-0.117 - 0.127 * sin(a), 0, 0.134 + 0.109 * cos(a)) for i in range(17) for a in [pi * i / 16]],
        0.013,
        7,
    )
    g.rod(brass, (0.404, 0, 0.321), (0.474, 0, 0.372), 0.027, 14, 0.082)
    g.rod(zinc, (0.474, 0, 0.372), (0.48, 0, 0.377), 0.084, 14)
    return g


def glasshouse():
    r = Site(grounds, "West walks   /   teaching glasshouse", (-44.19, 25.522, 0.031))
    g = Detail()
    g.box(paving, 0, 0, 0.014, 18.221, 8.333, 0.104)
    for s in [-1, 1]:
        g.box(asphalt, 0, s * 5.341, -0.006, 3.638, 2.821, 0.065)
        g.box(asphalt, s * 13.003, 0, -0.005, 7.979, 2.469, 0.062)
    for side in [-1, 1]:
        x = 9 * side
        g.box(brick, x, 0, 0.415, 0.163, 8, 0.733)
        g.box(blueglass, x, 0, 2.011, 0.018, 7.948, 2.411)
        g.polygon(blueglass, [(-4, 3.2), (4, 3.2), (0, 5.573)], 0, 0.012)
        k = len(g.v) - 6
        g.spin(k, x, 0, 0, pi / 2)
        for i in range(-4, 5):
            h = 5.566 - abs(i) * 0.584
            g.box(frame, x, i, (h + 0.4) / 2, 0.081, 0.079, h - 0.4)
        for z in [0.792, 1.362, 2.646, 3.193]:
            g.box(frame, x, 0, z, 0.102, 8.129, 0.079)
        y = side * 4
        for t in [-1, 1]:
            g.box(brick, 5 * t, y, 0.405, 8, 0.171, 0.738)
            g.box(blueglass, t * 5, y, 2, 0.821 * 9.69, 0.014, 2.426)
            for z in [0.736, 1.21, 2.509]:
                g.box(frame, t * 5, y, z, 8.023, 0.194 if z < 1 else 0.123, 0.092)
        g.box(frame, 0, y, 3.16, 18.514, 0.147, 0.145)
        g.box(blueglass, 0, y, 2.831, 2.044, 0.021, 0.644)
        g.box(frame, 0, y, 2.508, 2.14, 0.143, 0.147)
        for t in [-1, 1]:
            g.box(blueglass, t * 1.65, y * 1.023, 1.251, 1.142, 0.027, 2.364)
            g.box(frame, t * 1.65, y * 1.028, 0.332, 1.133, 0.043, 0.537)
            for d in [-0.547, 0.547]:
                g.box(frame, t * 1.65 + d, y * 1.028, 1.27, 0.074, 0.102, 2.421)
            for h in [0.624, 1.271, 2.445]:
                g.box(frame, t * 1.65, y * 1.028, h, 1.143, 0.124, 0.058)
            g.pipe(
                brass,
                [
                    (t * 1.133, y * 1.031, 0.974),
                    (t * 1.19, y * 1.049, 0.974),
                    (t * 1.19, y * 1.049, 1.421),
                    (t * 1.133, y * 1.031, 1.421),
                ],
                0.014,
                10,
            )
        for i in range(-9, 10):
            t = i
            if i:
                g.box(frame, t, y, 1.734, 0.081, 0.093, 2.853)
            g.rod(frame, (i, 0, 5.634), (i, 4.315 * side, 3.016), 0.049, 8)
            if i % 3 == 0:
                g.rod(frame, (i, 0, 3.24), (i, y, 3.24), 0.054, 8)
                g.rod(frame, (i, 0, 5.604), (i, y * 0.727, 3.24), 0.031, 7)
                if side > 0:
                    g.rod(frame, (i, 0, 3.24), (i, 0, 5.633), 0.026, 6)
        g.add(
            blueglass,
            [(-9.091, 0, 5.636), (9.091, 0, 5.636), (9.091, y * 1.073, 3.022), (-9.091, y * 1.073, 3.022)],
            [(0, 1, 2, 3)[::side]],
        )
        for u in [0.31, 0.67, 1.057]:
            g.box(frame, 0, y * u, 5.628 - u * 2.418, 18.323, 0.085, 0.076)
        g.pipe(
            frame,
            [
                (-8.812, y * 1.074, 0.083),
                (-8.812, y * 1.074, 2.897),
                (-8.73, y * 1.074, 3.033),
                (9.1, y * 1.074, 3.033),
            ],
            0.06,
            8,
        )
    g.box(frame, 0, 0, 5.644, 18.616, 0.172, 0.174)
    for j in range(19):
        g.turn(frame, j - 9, 0, [(5.701, 0.094), (5.782, 0.082), (5.942, 0.014)], 8)
    for j in range(-2, 3):
        g.box(bright, j * 3, 0, 3.071, 1.106, 0.111, 0.049)
        g.box(zinc, j * 3, 0, 3.128, 1.21, 0.141, 0.073)
        for dx in [-0.47, 0.47]:
            g.rod(zinc, (j * 3, 0, 3.253), (j * 3 + dx, 0, 3.147), 0.008, 6)
        r.light(j * 3, 0, 2.913, 0, 1.631, night=81)
    for dx in (-1.303, 1.303):
        g.box(frame, dx, -4.188, 2.97, 0.066, 0.397, 0.071)
    g.face(frame, 0, -4.369, 2.898, 2.991, 0.493, 0.106, 0.06)
    g.sign(vellum, "園芸部   /   BOTANY", 0, -4.426, 2.892, 2.068, 0.19)
    r.place("Palm house   /   iron trusses, open doors and ridge", g)
    for s in [-1, 1]:
        for j in range(3):
            r.place(
                "Kentia palm",
                lambda j=j: palm(j),
                s * 7.743,
                (j - 1) * 2.429,
                0.066,
                j * 0.724,
                key=("kentia", j),
            )
        for y in [-3.303, 3.303]:
            for j in range(2):
                x = s * (2.794 + j * 2.51)
                r.place(
                    "Potting bench", lambda: trestle(2.478, 1.039, 0.812, foot_z=-0.001), x, y, 0.067, key="nursery-bench"
                )
                for k in range(5):
                    for d in [0, 1]:
                        n = rand.randrange(6)
                        r.place(
                            "Plant nursery",
                            lambda n=n: pot(n),
                            x + (k - 2) * 0.446,
                            y - 0.221 + d * 0.453,
                            0.877,
                            rand.uniform(-0.5, 0.5),
                            key=("pot", n),
                        )
        for j in range(2):
            x = s * (2.568 + 2.503 * j)
            r.place("Potting bench", lambda: trestle(2.478, 1.039, 0.812, foot_z=-0.001), x, 0, 0.067, key="nursery-bench")
            for k in range(5):
                n = (4 + k + j) % 6
                r.place(
                    "Propagation",
                    lambda n=n: pot(n),
                    x + (k - 2) * 0.463,
                    0.228,
                    0.877,
                    0.236 * k,
                    key=("pot", n),
                )
            r.place("Galvanised watering can", can, x - 0.613, -0.238, 0.879, 0.149, key="watering-can")
            r.place(
                "Germination journal",
                lambda j=j: paper_set(j),
                x + 0.524,
                -0.206,
                0.883,
                -0.043,
                key=("papers", j),
            )
        for x in [-6, 4]:
            r.place(
                "Terracotta jardinière",
                lambda s=s: palm(int(s)),
                x,
                s * 5.12,
                0.012,
                key=("kentia", int(s)),
            ).scale = (0.943, 0.943, 0.889)
    for i in range(3):
        r.place("Work stool", stool, 2.176 + i * 1.681, -1.014, 0.067, key="stool")
    DISTRICT_VIEWS.extend(
        [
            r.view("orchard", "The botany club", (-3.476, -2.456, 1.437), (4.496, 0.479, 1.376), 22, 0.063),
            r.view("seedlings", "Propagation bench", (2.601, -1.108, 1.396), (2.096, -0.019, 1.065), 34),
            r.view(
                "glasshouse", "Iron and glass", (-11.814, -11.261, 1.673), (1.063, 0.492, 2.241), 25, 0.031
            ),
        ]
    )


pond()
glasshouse()
close()


def summerhouse():
    g = Detail()
    g.box(shade, 0, 0, 0.059, 8.989, 4.312, 0.121)
    for i in range(42):
        g.box(timber, 0, (i - 20.5) * 0.101, 0.143, 8.839, 0.096, 0.063)
    for s in [-1, 1]:
        y = s * 1.899
        for x in [-4, 0, 4]:
            g.box(pecan, x, y, 1.729, 0.19, 0.183, 3.184)
            g.box(honey, x, y, 0.512, 0.251, 0.258, 0.638)
            for z, w in [(0.253, 0.314), (0.836, 0.286), (2.64, 0.218), (3.123, 0.403)]:
                g.box(pecan, x, y, z, w, w, 0.092)
            for t in [-1, 1]:
                if abs(x + t) < 4:
                    g.rod(honey, (x, y, 2.524), (x + 0.839 * t, y, 3.234), 0.076, 8)
            g.rod(honey, (x, y, 2.52), (x, y - 0.727 * s, 3.216), 0.083, 8)
        g.box(pecan, 0, y, 3.249, 9.258, 0.197, 0.285)
        for j in range(9):
            g.box(timber, s * 4, (j - 4) * 0.391, 1.434, 0.093, 0.047, 2.887)
        for j in range(6):
            g.box(timber, s * 4, 0, 0.618 + j * 0.397, 0.063, 3.737, 0.067)
    for i in range(23):
        g.box(honey, 0.397 * (i - 11), 0, 3.459, 0.111, 4.671, 0.203)
    for i in range(8):
        g.box(pecan, 0, (i - 3.5) * 0.611, 3.606, 9.099, 0.092, 0.099)
    return g


def vine(n):
    r = Random(299 + n)
    g = Detail()
    for j in range(9):
        x = r.uniform(-0.6, 0.6)
        y = r.uniform(-0.387, 0.387)
        h = r.uniform(0.236, 0.568)
        g.pipe(fern, [(x + 0.043 * cos(i), y + 0.057 * sin(i), 0.06 - h * i / 8) for i in range(9)], 0.007, 6)
        for i in range(10):
            a = i * 2.401
            leaf(
                g,
                [clover, fern, grass][i % 3],
                (x, y, 0.094 + r.uniform(-0.198, 0.041)),
                a,
                0.247,
                -0.11,
                0.097,
                0.174,
            )
        for i in range(19):
            a = 2.401 * i
            t = i / 19
            v = 0.087 - 0.044 * t
            g.ell(
                (iris, lilac, pink, lilac)[(n + j + i) % 4],
                x + v * cos(a),
                y + v * sin(a),
                -0.091 - h * t,
                0.052 - 0.018 * t,
                0.046 - 0.014 * t,
                0.062 - 0.025 * t,
                5,
            )
    return g


def borders(r, x, y, n, angle=0, color=None):
    g = Detail()
    g.box(earth, 0, 0, 0.053, n, 0.729, 0.103)
    # One mitred frame, with a bevel on both edges of the coping. Separate
    # overlapping bars used to leave a cross-shaped seam at each corner.
    # The 55 mm batter and the 55 mm crown both clear the collision area
    # cutoff on the shortest (3 m) bed. A thin bevel left a gap over the
    # vertical face, catching the capsule as it rounded the corner.
    # Raise the spring line to keep the upward normal above the walk
    # survey's 0.52 cutoff on the diagonal route to the practice field.
    profile = [(0, -0.0165), (0, 0.058), (0.055, 0.139), (0.11, 0.139), (0.119, 0.129), (0.119, 0.094)]
    g.skin(
        shade,
        [
            [(sx * (n * 0.5 + 0.061 - d), sy * (0.424 - d), h) for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
            for d, h in profile
        ],
        smooth=False, caps=False,
    )
    r.place("Stone border", g, x, y, 0, angle, key=("edging", n))
    for i in range(n):
        v = i - (n - 1) / 2
        pos = x + v * cos(angle), y + v * sin(angle), 0.088
        col = color if color is not None else (int(abs(x + y)) + i // 3) % 6
        r.place(
            "Summer bedding",
            lambda col=col: spray(col),
            *pos,
            angle + rand.uniform(-0.127, 0.125),
            key=("flower-strip", col),
        ).scale = (1, 0.91, rand.uniform(0.861, 1.218))


def hedgerow(r, x, y, n, angle=0):
    for i in range(n):
        v = (i - (n - 1) / 2) * 1.123
        xy = r.point(x + v * cos(angle), y + v * sin(angle), 0)
        plant = garden["place"]("Summer hedge", garden["hedge"][i % 3], r.coll, xy, rand.uniform(0, tau))
        plant.scale = (1.58, 1.58, rand.uniform(0.88, 1.261))


def picnic_lunch(n):
    g = Detail()
    g.rounded(canvas if not n else pearl, 0, 0, 0.005, 0.693, 0.441, 0.009, 0.029)
    m = spruce if n else rose
    for s in [-1, 1]:
        g.box(m, 0, s * 0.186, 0.011, 0.648, 0.009, 0.002)
    g.rounded(pecan, 0, 0, 0.046, 0.328, 0.232, 0.069, 0.042, 0.006)
    g.rounded(birch, 0, 0, 0.084, 0.333, 0.238, 0.014, 0.047, 0.005)
    g.rounded(ink, 0, 0, 0.092, 0.314, 0.223, 0.011, 0.038, 0.003)
    g.rounded(paper, -0.063, 0, 0.107, 0.177, 0.207, 0.029, 0.024, 0.009)
    g.ell(rose, -0.063, 0, 0.132, 0.031, 0.031, 0.021, 8)
    r = Random(n)
    for i in range(224):
        g.ell(biscuit, r.uniform(-0.138, 0.011), r.uniform(-0.091, 0.091), 0.12, 0.006, 0.004, 0.004, 4)
    for j in range(6):
        x, y = 0.061 + 0.055 * (j % 2), 0.064 - (j // 2) * 0.064
        if j in (0, 4):
            # Two tightly rolled vegetables with a contrasting spiral cut.
            g.turn(fern, x, y, [(0.095, 0.021), (0.142, 0.024), (0.145, 0.019)], 12)
            g.pipe(
                mint,
                [
                    (
                        x + 0.017 * (1 - i / 28) * cos(i * 0.461),
                        y + 0.017 * (1 - i / 28) * sin(i * 0.461),
                        0.146,
                    )
                    for i in range(26)
                ],
                0.002,
                5,
            )
        elif j in (2, 3):
            g.rounded(lemon, x, y, 0.119, 0.045, 0.054, 0.043, 0.009, 0.006)
            for t in range(3):
                g.box(saffron, x, y + (t - 1) * 0.012, 0.141, 0.039, 0.002, 0.0013)
        else:
            g.ell(rose, x, y, 0.118, 0.026, 0.027, 0.024, 11)
            for i in range(5):
                a = tau * i / 5
                g.rod(fern, (x, y, 0.142), (x + 0.016 * cos(a), y + 0.016 * sin(a), 0.139), 0.004, 6, 0.0007)
    for d in [-0.011, 0.011]:
        g.rod(honey, (-0.161, d - 0.145, 0.014), (0.176, d - 0.145, 0.014), 0.004, 7, 0.006)
    g.turn(m, 0.244, 0.069, [(0.014, 0.044), (0.303, 0.044), (0.323, 0.036)], 13)
    g.turn(zinc, 0.244, 0.069, [(0.246, 0.044), (0.258, 0.045)], 13)
    g.turn(zinc, 0.244, 0.069, [(0.022, 0.046), (0.044, 0.045)], 13)
    return g


def canter():
    core = Site(grounds, "Inner gardens   /   reading lawns")
    for s in [-1, 1]:
        for i, (x, y) in enumerate(
            [(10.35, 79.65), (13.64, 99.33), (10.2, 101.35), (10.39, 70.39), (30.41, 95.1)]
        ):
            if i in [1, 2] and s > 0:
                continue
            if i % 2 == 0 or i == 3:
                core.place(
                    "Lacquered lunch box   /   tea and rice",
                    lambda s=s: picnic_lunch(int(s > 0)),
                    s * x + 0.411,
                    y,
                    0.8175,
                    rand.uniform(-0.178, 0.146),
                    key=("picnic", s),
                )
            if i > 0:
                core.place(
                    "Revision notes",
                    lambda i=i: paper_set(i),
                    s * x - 0.454,
                    y,
                    0.818,
                    rand.uniform(-0.21, 0.16) + pi,
                    key=("papers", i),
                )
        for y in (67, 82.26, 95.82, 105.92):
            borders(core, s * (8.61 if y == 82.26 else 6.462), y, 3, pi / 2, 3 if y < 83 else 0)
        for y in [84.116, 89.925]:
            borders(core, s * 24.66, y, 6, 0, 0 if y > 88 else 3)
            borders(core, s * 34.8, y, 5, 0, 0 if y > 88 else 3)
        for x in (23.232, 32.147):
            core.place("Reading bench", bench, s * x, 90.998, -0.008, key="cedar-bench")
    core.place("Poetry walk   /   timber pergola", summerhouse, 29.441, 103.495)
    for i in [-1, 1]:
        for j in range(8):
            k = rand.randrange(4)
            core.place(
                "Wisteria",
                lambda k=k: vine(k),
                25.876 + j * 1.034,
                103.495 + 2.039 * i,
                3.563,
                j * 0.346,
                key=("wisteria", k),
            )
        core.place("Quiet seat", bench, 29.441 + i * 2.526, 104.812, 0.1665, key="cedar-bench")
        core.place("Glazed tub", lambda: pot(3), 29.441 + i * 3.427, 102.256, 0.178, key=("pot", 3)).scale = (
            2.18,
            2.18,
            2.18,
        )
    g = Detail()
    g.slab(tile, 27.748, 31.166, 104.8, 110.13, 0.009, 0.049)
    g.slab(tile, 27.748, 31.166, 96.603, 101.616, 0.008, 0.049)
    core.place("Poetry walk   /   stone", g)
    DISTRICT_VIEWS.extend(
        [
            core.view(
                "picnic", "Lunch under the trees", (-9.748, 69.385, 1.457), (-10.136, 70.374, 0.938), 39
            ),
            core.view("pergola", "Wisteria walk", (22.163, 96.984, 1.343), (29.165, 103.854, 1.74), 27),
        ]
    )
    for s in [-1, 1]:
        for y in [38.05, 50.469, 70.09, 129.447, 150.612]:
            core.place("Recycling point", bin_pair, s * 64.661, y, -0.0045, -pi / 2 * s, key="street-bins")
        for y in (54, 78, 107.93, 127, 144.93):
            core.place("Lane bench", bench, s * 64.898, y, -0.008, -pi / 2 * s, key="cedar-bench")
            hedgerow(core, s * 66.274, y, 5, pi / 2)
        for y in [97.84, 105.243, 113.727, 129.731, 137.649, 145.485]:
            borders(core, s * 38.132, y, 5, pi / 2, 3 if y < 120 else 0)
        for y in [53.018, 74.283, 103.617, 128.182, 145.41]:
            borders(core, s * 72.868, y, 7, pi / 2, 4 if s > 0 else 3)
        for x, y in [(32.01, 14.03), (55.185, 14.03), (54.828, 36.962), (30.811, 36.941), (33.791, 46.997)]:
            borders(core, s * x, y, 5, 0, 4 if y < 30 else 0)
        hedgerow(core, s * 22.797, 28.649, 4, pi / 2)
        hedgerow(core, s * 22.797, 51.831, 9, pi / 2)
        hedgerow(core, s * 58.169, 54.951, 11, pi / 2)
        hedgerow(core, s * 58.834, 72.918, 16, pi / 2)
        for x in [16.47, 31.2]:
            borders(core, s * x, 134.642, 7)
    # Keep greenery to the backs of the stair wings and clear of entrance piers.
    for side in [-1, 1]:
        for y in (108.21, 116.77, 130.883, 137.258, 145.86):
            hedgerow(core, 58.549 * side, y, 4, pi / 2)
        for y in (106.54, 120.233, 135.384, 146.226):
            borders(core, 59.282 * side, y, 5, pi / 2, 3)
    # Behind the school. A small utility area follows the garden-tools view.
    r = Site(grounds, "Behind the school   /   gardeners' entrance", (57.6, 100.954, 0.034), pi / 2)
    r.place("Watering can", can, -0.147, -0.043, 0.011, -0.772, key="watering-can")
    g = Detail()
    g.turn(
        zinc,
        0,
        0,
        [
            (0, 0.123),
            (0.013, 0.129),
            (0.303, 0.166),
            (0.317, 0.175),
            (0.326, 0.161),
            (0.315, 0.155),
            (0.032, 0.12),
        ],
        22,
    )
    g.pipe(
        iron,
        [
            (0.178 * cos(pi * j / 20), 0.021 * sin(pi * j / 20), 0.261 + 0.178 * sin(pi * j / 20))
            for j in range(21)
        ],
        0.006,
        6,
    )
    g.turn(aqua, 0, 0, [(0.136, 0.138), (0.166, 0.143)])
    g.rod(honey, (0.154, -0.366, 0.239), (0.511, 0.115, 1.274), 0.022)
    g.rod(rose, (0.494, 0.091, 1.218), (0.569, 0.205, 1.425), 0.029)
    g.rod(iron, (0.151, -0.362, 0.244), (0.093, -0.467, 0.068), 0.018)
    g.ell(zinc, 0.099, -0.471, 0.073, 0.089, 0.124, 0.027, 13)
    r.place("Trowel and pail", g, 0.436, -0.232, 0)
    g = Detail()
    for j in range(6):
        g.pipe(
            fern,
            [
                (
                    0.46 * cos(i * tau / 44),
                    0.264 * sin(i * tau / 44),
                    0.024 + j * 0.039 + 0.003 * sin(i + j),
                )
                for i in range(45)
            ],
            0.019,
            7,
        )
    g.pipe(
        fern,
        [
            (0.451, 0, 0.214),
            (0.458, 0.172, 0.195),
            (0.374, 0.289, 0.133),
            (0.208, 0.366, 0.032),
            (-0.205, 0.411, 0.019),
            (-0.693, 0.252, 0.021),
        ],
        0.018,
        7,
    )
    g.rod(brass, (-0.675, 0.251, 0.024), (-0.808, 0.206, 0.027), 0.028, 9)
    r.place("Hose and brass fitting", g, 1.821, -0.436)
    DISTRICT_VIEWS.append(
        r.view("garden-passage", "Behind the school", (-5.468, -2.611, 1.304), (0.321, -0.94, 1.215), 27)
    )


canter()
close()
