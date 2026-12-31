"""Street hardware, wheels, planting furniture and the school map. All distances in metres."""

from math import cos, pi, sin, tau

from craft import (
    glazing,
    gold,
    iron,
    ivory,
    mat,
    roof,
)
from joinery import arc_rect, brass, chrome, ink, paper
from teaching.atelier import (
    Detail,
    aqua,
    biscuit,
    bright,
    fern,
    graphite,
    honey,
    mint,
    navy,
    pearl,
    pecan,
    rose,
    spruce,
    terracotta,
    vellum,
    zinc,
)

smoke = glazing("Shelter • wired safety glass", "257e8a", 0.826)
pale = mat("Street • pearl lacquer", "ede4d2", 0.231, 0.223)
rubber = mat("Bicycle • Schwalbe tyre", "242123", 0.611, grain=325, other="383732", bump=0.0004)
colorways = [
    mat("Frame • " + k, m, 0.261, 0.471)
    for k, m in [
        ("Twilight", "285685"),
        ("Sage", "6b9774"),
        ("Persimmon", "cd5e35"),
        ("Cream", "fff3d4"),
        ("Mauve", "8d7199"),
    ]
]
sodium = mat("Street • amber lens", "fda727", 0.242, glow=1.3, night=3.5)
walkgreen = mat("Crossing • go", "30eebb", 0.17, glow=2.11, night=4.33)
asphalt = mat("Paths • granite chips", "a69f94", 0.82, grain=42, other="c2bcb2", bump=0.008, floor=True)
hydrant = mat("Street • orange enamel", "b94e2d", 0.38)


def loop_y(g, m, x, y, z, r, r1, n=42):
    g.pipe(m, [(x + r * cos(j * tau / n), y, z + r * sin(j * tau / n)) for j in range(n + 1)], r1, 7)


def wheel(g, x):
    z = 0.348
    loop_y(g, rubber, x, 0, z, 0.322, 0.026)
    loop_y(g, ivory, x, 0, z, 0.303, 0.009)
    loop_y(g, chrome, x, 0, z, 0.289, 0.011)
    g.rod(chrome, (x, -0.106, z), (x, 0.107, z), 0.022, 12)
    for s in [-1, 1]:
        g.rod(zinc, (x, s * 0.039, z), (x, s * 0.047, z), 0.052, 20)
        g.rod(iron, (x, s * 0.099, z), (x, s * 0.114, z), 0.016, 6)
        for i in range(14):
            t = tau * (i + (0.5 if s == 1 else 0)) / 14
            a = t + s * 0.212
            g.rod(
                zinc,
                (x + 0.042 * cos(t), s * 0.044, z + 0.042 * sin(t)),
                (x + 0.29 * cos(a), 0, z + 0.29 * sin(a)),
                0.0017,
                4,
            )
    g.box(sodium, x + 0.167, 0, z + 0.119, 0.041, 0.014, 0.017, 0.32)


def bicycle(n):
    g = Detail()
    m = colorways[n]
    for x in [-0.562, 0.562]:
        wheel(g, x)
        pts = [
            (x + 0.367 * cos(0.21 + i * 0.158), 0, 0.348 + 0.367 * sin(0.21 + i * 0.158)) for i in range(19)
        ]
        for j in [-1, 0, 1]:
            g.pipe(m, [(u, j * 0.019, v) for u, y, v in pts], 0.011, 6)
    for s in [-1, 1]:
        g.pipe(
            m,
            [(-0.567, s * 0.082, 0.353), (-0.248, s * 0.051, 0.308), (-0.129, s * 0.033, 0.289)],
            0.016,
            7,
        )
        g.rod(m, (-0.561, s * 0.074, 0.348), (-0.217, s * 0.033, 0.768), 0.014)
        g.pipe(
            m,
            [
                (0.562, s * 0.074, 0.348),
                (0.484, s * 0.069, 0.389),
                (0.376, s * 0.039, 0.719),
                (0.348, s * 0.012, 0.755),
            ],
            0.017,
            8,
        )
        for x in [-0.562, 0.562]:
            g.rod(zinc, (x, s * 0.081, 0.348), (x + 0.289, s * 0.03, 0.587), 0.004, 6)
        g.rod(chrome, (-0.563, s * 0.093, 0.351), (-0.707, s * 0.079, 0.781), 0.007, 6)
        g.rod(chrome, (-0.793, s * 0.093, 0.776), (-0.282, s * 0.093, 0.776), 0.009, 7)
    for i in range(6):
        g.rod(zinc, (-0.77 + i * 0.089, -0.093, 0.774), (-0.77 + i * 0.089, 0.093, 0.774), 0.007, 7)
    g.rod(m, (-0.129, 0, 0.289), (-0.232, 0, 0.8), 0.024)
    g.rod(chrome, (-0.22, 0, 0.759), (-0.261, 0, 0.932), 0.017)
    g.rod(m, (0.365, 0, 0.691), (0.283, 0, 0.949), 0.029)
    g.rod(chrome, (0.29, 0, 0.882), (0.24, 0, 1.096), 0.023)
    g.pipe(m, [(-0.129, 0, 0.285), (0.102, 0, 0.406), (0.34, 0, 0.778)], 0.024, 8)
    g.pipe(
        m,
        [(-0.202, 0, 0.675 if n % 2 else 0.468), (0.023, 0, 0.669 if n % 2 else 0.542), (0.311, 0, 0.859)],
        0.021,
        7,
    )
    g.ell(pecan, -0.269, 0, 0.919, 0.107, 0.103, 0.051, 13)
    g.ell(pecan, -0.185, 0, 0.921, 0.109, 0.044, 0.032, 11)
    g.ell(rose, -0.768, 0, 0.761, 0.026, 0.023, 0.03, 9)
    for s in [-1, 1]:
        z = 0.289 + 0.129 * s
        x = -0.129 - 0.067 * s
        g.rod(chrome, (-0.129, s * 0.083, 0.289), (x, s * 0.108, z), 0.012)
        g.rod(iron, (x, s * 0.113, z), (x, s * 0.19, z), 0.019)
        g.box(rubber, x, s * 0.151, z, 0.058, 0.091, 0.024)
        g.pipe(iron, [(-0.562, -0.062, 0.348 + s * 0.065), (-0.129, -0.062, 0.289 + s * 0.094)], 0.005, 6)
        g.pipe(
            chrome,
            [
                (0.24, 0, 1.096),
                (0.263, 0.124 * s, 1.101),
                (0.204, 0.199 * s, 1.142),
                (0.093, 0.29 * s, 1.163),
            ],
            0.014,
            7,
        )
        g.rod(pecan, (0.151, 0.244 * s, 1.151), (0.047, 0.317 * s, 1.167), 0.022)
        g.pipe(
            ink,
            [
                (0.151, 0.252 * s, 1.122),
                (0.278, 0.232 * s, 1.11),
                (0.382, 0.083 * s, 0.993),
                (0.369, 0.021 * s, 0.793),
            ],
            0.004,
            6,
        )
    g.ell(chrome, 0.193, 0.212, 1.161, 0.038, 0.032, 0.025, 9)
    g.rod(chrome, (-0.45, 0.065, 0.363), (-0.591, 0.224, 0.003), 0.007)
    for x, z, r in [(-0.562, 0.348, 0.064), (-0.129, 0.289, 0.095)]:
        loop_y(g, zinc, x, -0.069, z, r, 0.008, 22)
        for j in range(6):
            a = tau * j / 6
            g.rod(chrome, (x, -0.069, z), (x + r * cos(a), -0.069, z + r * sin(a)), 0.005, 6)
    if n != 4:
        for j in range(6):
            z = 0.752 + j * 0.045
            g.pipe(
                iron,
                [
                    (0.561 + s * (0.13 + 0.007 * j), v * (0.153 + 0.01 * j), z)
                    for s, v in [(-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1)]
                ],
                0.005 if j != 5 else 0.008,
                6,
            )
        for j in range(8):
            for s in [-1, 1]:
                g.rod(
                    iron,
                    (0.561 + s * 0.13, (j - 3.5) * 0.044, 0.752),
                    (0.561 + s * 0.165, (j - 3.5) * 0.058, 0.977),
                    0.003,
                    5,
                )
                g.rod(
                    iron,
                    (0.561 + (j - 3.5) * 0.037, s * 0.153, 0.752),
                    (0.561 + (j - 3.5) * 0.047, s * 0.203, 0.977),
                    0.003,
                    5,
                )
        g.box(iron, 0.561, 0, 0.752, 0.268, 0.302, 0.017)
        g.rod(zinc, (0.318, 0, 0.883), (0.441, 0, 0.851), 0.015, 8)
        if n == 1:
            g.rounded(honey, 0.541, 0, 0.904, 0.166, 0.265, 0.261, 0.027, 0.017)
            g.pipe(
                pecan,
                [
                    (0.547, -0.09, 1.013),
                    (0.547, -0.074, 1.092),
                    (0.547, 0.072, 1.092),
                    (0.547, 0.08, 1.013),
                ],
                0.009,
                6,
            )
    return g


def rack(r, x, y, a=0):
    g = Detail()
    g.rounded(asphalt, 0, 0, 0.027, 12.53, 3.251, 0.065, 0.212)
    for p in range(4):
        xx = -5.949 + 3.966 * p
        g.rounded(zinc, xx, 0.775, 1.367, 0.101, 0.109, 2.69)
        g.box(iron, xx, 0.775, 0.166, 0.16, 0.154, 0.224)
        for i in [-1, 1]:
            g.rod(zinc, (xx, 0.775, 2.186), (xx, 0.601 + i * 0.924, 2.611 - 0.086 * i), 0.037)
        # Socket for the pair of knee braces and a through-pin at the joint.
        g.turn(iron, xx, 0.775, [
            (2.117, 0.07), (2.13, 0.084), (2.247, 0.084), (2.265, 0.069)
        ], 12, flat_caps=True)
        g.rod(zinc, (xx - 0.092, 0.775, 2.19), (xx + 0.092, 0.775, 2.19), 0.022, 6, flat_caps=True)
        g.rod(zinc, (xx, -1.446, 2.79), (xx, 1.457, 2.518), 0.053)
    for i in range(12):
        yy = -1.421 + 0.265 * i
        g.box(pale, 0, yy, 2.745 - 0.093 * yy, 12.322, 0.281, 0.052)
        g.box(zinc, 0, yy, 2.781 - 0.093 * yy, 12.322, 0.022, 0.064)
    for s in [-1, 1]:
        edge = s * 1.544
        g.box(spruce, 0, edge, 2.714 - edge * 0.093, 12.426, 0.092, 0.225)
        g.box(ivory, 0, edge * 1.036, 2.724 - edge * 0.093, 12.432, 0.025, 0.037)
    for j in range(12):
        xx = (j - 5.5) * 0.955
        for s in [-1, 1]:
            # Swaged feet follow the two tube tangents. The flares sit on
            # the slab, outside the wheel channel and below the tyre stays.
            for v in (0.266, 1.107):
                g.turn(iron, xx + s * 0.145, v, [
                    (0.0595, 0.039), (0.067, 0.039), (0.074, 0.025), (0.084, 0.019), (0.086, 0.008)
                ], 8, caps=(False, False))
            g.pipe(
                chrome,
                [
                    (xx + s * 0.145, v, z)
                    for v, z in [
                        (0.263, 0.057),
                        (0.323, 0.338),
                        (0.399, 0.433),
                        (0.896, 0.433),
                        (0.996, 0.401),
                        (1.115, 0.051),
                    ]
                ],
                0.016,
                7,
            )
        g.box(paper, xx + 0.476, -0.281, 0.061, 0.047, 2.467, 0.005)
    g.face(spruce, 0, -1.6, 2.567, 1.806, 0.407, 0.056, 0.02)
    g.sign(ivory, "自転車置場", 0, -1.632, 2.569, 1.069, 0.193)
    r.place("Cycle shelter   /   rails and numbered places", g, x, y, 0, a, key="rack")
    for i, n in enumerate([1, 2, 3, 0, None, 3, 4, 0, None, 1, 4, 2]):
        if n is None:
            continue
        xx = (i - 5.5) * 0.955
        r.place(
            "City bicycle   /   step through" if n % 2 == 0 else "Commuter   /   diamond frame",
            lambda n=n: bicycle(n),
            x + xx * cos(a),
            y + xx * sin(a),
            0.058,
            a + pi / 2 + 0.021 * sin(6 * i),
            key=("bike", n),
        )
    for v in [-4, 0, 4]:
        r.light(x + v * cos(a), y + v * sin(a), 2.381, 0, night=56)


def bench():
    g = Detail()
    for x in [-0.886, 0.886]:
        for s in [-1, 1]:
            g.rod(iron, (x, s * 0.221, 0.014), (x, s * 0.153, 0.428), 0.036)
            g.box(iron, x, s * 0.221, 0.0385, 0.114, 0.127, 0.061)
        g.rod(brass, (x - 0.041, 0.291, 0.685), (x + 0.041, 0.291, 0.685), 0.014, 8, flat_caps=True)
        g.pipe(iron, [(x, -0.253, 0.427), (x, 0.238, 0.427), (x, 0.259, 0.553), (x, 0.357, 0.914)], 0.036)
        g.pipe(iron, [(x, -0.203, 0.451), (x, -0.195, 0.594), (x, -0.091, 0.685), (x, 0.29, 0.685)], 0.024, 8)
    for i in range(5):
        g.rounded(honey, 0, -0.209 + i * 0.102, 0.468, 2.129, 0.096, 0.053, 0.019, 0.007, 2)
        g.rounded(honey, 0, 0.219 + i * 0.021, 0.562 + i * 0.081, 2.129, 0.054, 0.075, 0.016, 0.008, 2)
        for x in [-0.886, 0.886]:
            y, z = 0.219 + i * 0.021, 0.562 + i * 0.081
            g.rod(brass, (x, y - 0.025, z), (x, y - 0.030, z), 0.009, 8, flat_caps=True)
            g.turn(brass, x, -0.209 + i * 0.102, [(0.494, 0.008), (0.497, 0.009)], 6)
    return g


def bin_pair():
    g = Detail()
    for s in [-1, 1]:
        x = s * 0.267
        # Open transitions at both bands avoid hidden collision plates.
        def rim(z, w, d, r, center=x):
            return [(center + u, v, z) for u, v in arc_rect(w, d, r, 3)]

        foot = rim(0.0045, 0.48, 0.47, 0.064)
        lower = rim(0.1155, 0.49, 0.482, 0.067)
        upper = rim(0.939, 0.49, 0.482, 0.067)
        lid = rim(1.017, 0.482, 0.472, 0.051)
        g.skin(iron, [foot, rim(0.022, 0.496, 0.486, 0.072),
                      rim(0.105, 0.496, 0.486, 0.072), lower], caps=False)
        g.skin(spruce, [lower, upper], caps=False)
        g.skin(iron, [upper, rim(0.948, 0.514, 0.504, 0.067),
                      rim(1.001, 0.514, 0.504, 0.067), lid], caps=False)
        g.add(iron, foot, [tuple(reversed(range(len(foot))))])
        g.add(iron, lid, [tuple(range(len(lid)))])
        for j in range(6):
            g.rounded(honey, x + (j - 2.5) * 0.065, -0.243, 0.423, 0.05, 0.021, 0.646, 0.007, 0.003, 1)
        g.face(paper, x, -0.246, 0.833, 0.291, 0.086, 0.013, 0.012)
        g.sign(ink, "紙" if s < 0 else "容器", x, -0.254, 0.834, 0.104, 0.054)
        g.turn(graphite, x, 0, [(1.016, 0.159), (1.018, 0.159)], flat_caps=True, caps=(False, True))
        g.turn(zinc, x, 0, [
            (1.017, 0.177), (1.028, 0.175), (1.033, 0.169),
            (1.033, 0.162), (1.028, 0.157), (1.018, 0.157)
        ], caps=(False, False))
    return g


def stop_board():
    g = Detail()
    g.turn(
        iron,
        0,
        0,
        [(0, 0.324), (0.052, 0.351), (0.157, 0.244), (0.244, 0.134), (0.296, 0.088), (2.622, 0.063)],
    )
    for z, radius in [(0.536, 0.091), (2.044, 0.076)]:
        g.turn(zinc, 0, 0, [(z - 0.026, radius), (z, radius + 0.012), (z + 0.021, radius)], 12, flat_caps=True)
    for x in (-0.345, 0.345):
        for z in (0.629, 1.962):
            g.rod(zinc, (x, -0.15, z), (x, -0.16, z), 0.011, 8, flat_caps=True)
    g.face(pale, 0, -0.098, 1.291, 0.814, 1.452, 0.081, 0.034)
    g.face(spruce, 0, -0.144, 1.296, 0.753, 1.394, 0.021, 0.03)
    g.face(paper, 0, -0.157, 1.239, 0.703, 1.191, 0.009, 0.01)
    g.sign(pearl, "発車時刻表", 0, -0.158, 1.905, 0.441, 0.088)
    g.sign(spruce, "中央駅 行き", 0, -0.165, 1.731, 0.443, 0.086)
    g.box(iron, 0, -0.167, 1.647, 0.658, 0.002, 0.012)
    for j in range(8):
        z = 1.558 - 0.109 * j
        g.box(rose if j == 6 else spruce, -0.267, -0.166, z, 0.101, 0.003, 0.097)
        g.sign(paper, str(j + 6), -0.267, -0.17, z, 0.069, 0.054)
        for i in range(5):
            minute = (2 if j in (1, 2, 4) else 5) + i * 12
            g.sign(navy, f"{minute:02}", -0.142 + i * 0.104, -0.166, z, 0.067, 0.052)
        g.box(zinc, 0.058, -0.166, z - 0.054, 0.557, 0.002, 0.004)
    g.sign(ink, "CENTRAL STATION", 0, -0.166, 0.697, 0.416, 0.038)
    for s in [-1, 1]:
        k = len(g.v)
        for m, y, rad in [(spruce, -0.047, 0.472), (ivory, -0.091, 0.426), (spruce, -0.113, 0.411)]:
            g.rod(m, (0, y + 0.044, 2.504), (0, y, 2.504), rad, 42)
        g.sign(pale, "学園前", 0, -0.116, 2.504, 0.587, 0.169)
        g.sign(pale, "TRACEN", 0, -0.116, 2.332, 0.389, 0.069)
        g.spin(k, 0, 0, 0, pi if s > 0 else 0)
    return g


def canopy(g):
    """One folded sheet. Smooth across each skin, hard at the cut ends."""
    span = 3.8485
    stations = [1.0705 * i / 12 for i in range(-12, 13)]
    verts = []
    skins, sides = [], []
    for y in stations:
        z = 2.854 - 0.294 * y * y
        k = len(verts)
        verts.extend([(-span, y, z), (span, y, z), (span, y, z - 0.083), (-span, y, z - 0.083)])
        if k:
            skins.extend([(k - 4, k - 3, k + 1, k), (k - 2, k - 1, k + 3, k + 2)])
            sides.extend([(k - 3, k - 2, k + 2, k + 1), (k - 1, k - 4, k, k + 3)])
    end = len(verts) - 4
    sides.extend([(3, 2, 1, 0), (end, end + 1, end + 2, end + 3)])
    g.smooth.extend(range(len(g.f), len(g.f) + len(skins)))
    g.add(pale, verts, skins + sides)
    for x in (-span, span):
        g.pipe(zinc, [(x, y, 2.84 - 0.294 * y * y) for y in stations], 0.014, 8)


def shelter(r, x, y, a=0):
    g = Detail()
    for i in [-1, 1]:
        # One sill per elevation, shared by both glass panels.
        g.box(zinc, 0, 0.708, 1.291 + i * 0.918, 7.376, 0.061, 0.055)
        g.box(smoke, 3.644 * i, 0, 1.294, 0.033, 1.383, 1.869)
        for k in [-1, 1]:
            g.box(iron, i * 3.638, k * 0.669, 1.324, 0.08, 0.084, 2.623)
        for j in range(3):
            g.box(pale, 3.644 * i, 0, 1.212 + 0.082 * j, 0.059, 1.376, 0.031)
        g.box(smoke, 1.82 * i, 0.712, 1.287, 3.564, 0.024, 1.858)
    for i in range(5):
        xx = (i - 2) * 1.814
        g.box(iron, xx, 0.713, 1.343, 0.117, 0.119, 2.671)
        g.rod(iron, (xx, 0.733, 1.908), (xx, -0.255, 2.687), 0.046, flat_caps=True)
        g.pipe(iron, [(xx, t * 0.103, 2.719 - 0.0031 * t * t) for t in range(-10, 11)], 0.056, 7)
        # Mount the diffuser beside the diagonal brace. Both brackets
        # return to the bow, leaving the strip clear of the stays.
        lamp_x = xx + (0.16 if xx < 0 else -0.16)
        for y_mount in (-0.48, 0.48):
            g.rod(zinc, (xx, y_mount, 2.629), (lamp_x, y_mount, 2.558), 0.017, 8, flat_caps=True)
            g.turn(iron, lamp_x, y_mount, [(2.5485, 0.034), (2.56, 0.034), (2.575, 0.021)], 8, flat_caps=True)
        g.box(bright, lamp_x, 0, 2.524, 0.094, 1.365, 0.049)
    canopy(g)
    deck = 0.04 if y > -10 else 0.045
    for s in [-1, 1]:
        # Fold the aluminium return under the eave. Only the broad front
        # and back faces carry collision, away from the sign lettering.
        g.skin(spruce, [
            [(x_end, s * (1.101 + dy), 2.492 + dz)
             for dy, dz in [(-0.051, -0.108), (-0.031, -0.128), (0.031, -0.128), (0.051, -0.108),
                            (0.051, 0.112), (0.035, 0.128), (-0.035, 0.128), (-0.051, 0.112)]]
            for x_end in (-3.863 * s, 3.863 * s)
        ], smooth=False)
        # Return each downpipe to a rear upright and kick the outlet
        # towards the verge. Keep it inside the drip line.
        post = s * 3.628
        g.pipe(zinc, [(post, dy, dz) for dy, dz in (
            (1.094, 2.426), (1.094, 2.32), (1.062, 2.263), (0.899, 2.157),
            (0.862, 2.099), (0.862, 0.235), (0.883, 0.181), (1.024, 0.117),
        )], 0.048, 10)
        g.turn(iron, post, 1.094, [(2.318, 0.054), (2.363, 0.079), (2.396, 0.079)], 10, flat_caps=True)
        for h in (0.398, 1.919):
            g.turn(iron, post, 0.862, [(h - 0.018, 0.051), (h + 0.018, 0.053)], 10, flat_caps=True)
            g.box(iron, post, 0.789, h, 0.058, 0.082, 0.041)
        g.rounded(zinc, post, 0.713, 0.05, 0.232, 0.223, 0.078, 0.026, 0.008, 2)
        g.box(gold, 0, 1.155 * s, 2.414, 7.733, 0.029, 0.021)
        r.place(
            "Stop bench",
            bench,
            x + 1.676 * s * cos(a),
            y + 0.163 * cos(a),
            deck - 0.009,
            a,
            key="cedar-bench",
        )
    g.sign(ivory, "トレセン学園前     /     TRACEN ACADEMY", 0, -1.156, 2.516, 3.657, 0.154)
    r.place("Station   /   curved canopy", g, x, y, deck - 0.011, a, key="station")
    r.place(
        "Bus   /   departures",
        stop_board,
        x + 4.421 * cos(a),
        y - 0.685 * cos(a),
        deck,
        a,
        key="departures",
    )
    r.place(
        "Street   /   recycling",
        bin_pair,
        x - 4.639 * cos(a),
        y + 0.223 * cos(a),
        deck - 0.0045,
        a,
        key="street-bins",
    )
    for j in [-1, 1]:
        r.light(x + j * 1.894, y, 2.366, 0, night=81)


def map_panel(*, outdoor=False):
    g = Detail()
    for s in [-1, 1]:
        if outdoor:
            g.rounded(iron, 1.282 * s, 0, 1.236, 0.096, 0.139, 2.372)
            g.rounded(zinc, 1.282 * s, 0, 0.09, 0.224, 0.277, 0.142, 0.025, 0.009)
        else:
            g.rounded(iron, 1.282 * s, 0, 1.211, 0.096, 0.139, 2.422)
            g.rounded(zinc, 1.282 * s, 0, 0.083, 0.224, 0.277, 0.156, 0.025, 0.009)
    g.face(zinc, 0, -0.114, 1.683, 3.011, 1.863, 0.111, 0.061)
    # One rolled gasket around the guide, with no joint at the corners.
    g.skin(iron, [
        [(x, y, z + 1.683) for x, z in arc_rect(2.966 + 2 * r, 1.819 + 2 * r, 0.05 + r)]
        for r, y in [(0.011, -0.167), (0.01, -0.176), (0.005, -0.181),
                     (-0.005, -0.181), (-0.01, -0.176), (-0.011, -0.167)]
    ], caps=False)
    for x in (-1.482, 1.482):
        for z in (0.949, 2.417):
            g.rod(zinc, (x, -0.174, z), (x, -0.184, z), 0.016, 8, flat_caps=True)
    g.face(pale, 0, -0.173, 1.683, 2.932, 1.783, 0.014, 0.021)
    g.box(spruce, 0, -0.184, 2.41, 2.916, 0.012, 0.289)
    g.sign(ivory, "校 内 案 内 図", 0, -0.192, 2.412, 1.087, 0.149)
    g.box(spruce, 0, -0.183, 0.86, 2.913, 0.009, 0.121)
    g.sign(ivory, "TRACEN    ACADEMY    /    CAMPUS    DIRECTORY", 0, -0.19, 0.863, 1.39, 0.039)
    g.box(fern, 0, -0.182, 1.533, 1.153, 0.006, 1.077)
    for n in range(3):
        r = 0.199 - n * 0.026
        p = [
            (0.241 * s + r * cos(t), -0.194, 1.93 + r * sin(t))
            for s in [1, -1]
            for j in range(25)
            for t in [pi * (j / 24 - 0.5 * s)]
        ]
        g.pipe((spruce, terracotta, vellum)[n], p + [p[0]], 0.014, 6)
    g.box(vellum, 0, -0.196, 1.328, 0.053, 0.006, 0.677)
    for s in [-1, 1]:
        for xx in [0.259, 0.436]:
            g.box(vellum, s * xx, -0.196, 1.326, 0.023, 0.006, 0.613)
        for xx in [0.154, 0.467]:
            for i in range(3):
                g.box((pale, biscuit, pale)[i], xx * s, -0.202, 1.141 + i * 0.176, 0.107, 0.008, 0.121)
    g.box(ivory, 0, -0.199, 1.572, 0.462, 0.008, 0.071)
    g.box(aqua, 0.354, -0.202, 1.208, 0.099, 0.009, 0.171)
    g.box(mint, -0.353, -0.202, 1.208, 0.132, 0.009, 0.278)
    g.rod(rose, (0, -0.212, 1.051), (0, -0.219, 1.051), 0.039, 18)
    items = [
        ("正門", "本館", "図書室", "保健室", "講堂", "食堂"),
        ("練習場", "体育館", "プール", "運動場", "クラブ棟", "学生寮"),
    ]
    for i, labels in enumerate(items):
        x = 2.001 * (i - 0.5)
        for j, name in enumerate(labels):
            z = 2.11 - j * 0.191
            m = roof if not i else rose
            g.box(m, x, -0.189, z, 0.714, 0.01, 0.165)
            g.sign(ivory, name, x + 0.056, -0.197, z, 0.427, 0.073)
            g.sign(ivory, str(j + 1 + 6 * i), x - 0.261, -0.197, z, 0.068, 0.063)
    # Numbered enamel pins tie the plan to the two legends.
    for i, (x, z) in enumerate(
        (
            (0, 1.052),
            (0, 1.573),
            (-0.169, 1.572),
            (0.19, 1.575),
            (-0.169, 1.316),
            (0.179, 1.354),
            (0, 1.927),
            (0.467, 1.316),
            (0.352, 1.196),
            (-0.362, 1.191),
            (-0.471, 1.329),
            (0.385, 1.044),
        ),
        1,
    ):
        g.rod(roof if i < 7 else rose, (x, -0.212, z), (x, -0.223, z), 0.045, 16)
        g.sign(ivory, str(i), x, -0.225, z, 0.052 if i > 9 else 0.031, 0.041)
    g.rounded(spruce, 0, -0.094, 2.674, 3.218, 0.572, 0.136, 0.045, 0.018)
    g.box(bright, 0, -0.306, 2.594, 2.918, 0.059, 0.025)
    return g
