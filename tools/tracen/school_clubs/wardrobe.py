"""Student art materials, sewing equipment and uniform fitting."""

from math import cos, pi, sin, tau

from craft import gold, iron
from joinery import arc_rect, brass, chrome
from school_clubs.stage import mirror
from teaching.atelier import (
    Detail,
    art,
    birch,
    honey,
    palette,
    pearl,
    pecan,
    porcelain,
    rose,
    spruce,
    stool,
    trestle,
    zinc,
)


def easel(n=0):
    g = Detail()
    for side in [-1, 1]:
        g.rod(
            honey, (side * 0.483, -0.164, 0.008), (side * 0.088, 0.085, 1.954), 0.033, 6
        )
        g.rod(
            honey, (side * 0.401, 0.539, 0.008), (side * 0.045, 0.111, 1.75), 0.032, 6
        )
        for x, y in ((0.483, -0.164), (0.401, 0.539)):
            g.turn(pecan, side * x, y, [(0, 0.037), (0.011, 0.038), (0.026, 0.032)], 8, flat_caps=True)
    # Through pin, washers and end caps at the rear-leg pivot.
    g.rod(brass, (-0.184, 0.086, 1.753), (0.184, 0.086, 1.753), 0.011, 10, flat_caps=True)
    for side in (-1, 1):
        g.rod(iron, (side * 0.142, 0.086, 1.753), (side * 0.176, 0.086, 1.753), 0.027, 12, flat_caps=True)
        g.rod(brass, (side * 0.176, 0.086, 1.753), (side * 0.187, 0.086, 1.753), 0.019, 6, flat_caps=True)
    g.rounded(honey, 0, 0.043, 1.415, 0.067, 0.066, 1.595, 0.008, 0.004, 1)
    g.rounded(birch, 0, -0.147, 0.706, 1.106, 0.205, 0.074, 0.015, 0.003, 2)
    g.rod(pecan, (-0.533, -0.249, 0.743), (0.533, -0.249, 0.743), 0.008, 8, flat_caps=True)
    g.rounded(pecan, 0, -0.109, 0.748, 0.869, 0.026, 0.014, 0.009, 0.003, 1)
    a = art(n, 0.835, 1.081)
    k = len(g.v)
    g.v.extend(a.v)
    g.f.extend([tuple(i + k for i in f) for f in a.f])
    labels = list(a.slots)
    g.indices.extend([g.slots.setdefault(labels[t], len(g.slots)) for t in a.indices])
    # A narrow welt follows the framed canvas at its original pitch.
    g.skin(
        honey,
        [[(u, y, -v) for u, v in arc_rect(0.835 + 2 * d, 1.081 + 2 * d, 0.014 + d, 2)]
         for y, d in ((-0.001, -0.012), (-0.008, -0.009), (-0.009, -0.003), (0.002, 0.002), (0.048, 0.002))],
        smooth=False, caps=False,
    )
    g.transform(k, lambda x, y, z: (x, y - 0.122 + 0.131 * z, 1.276 + z))
    g.rounded(birch, 0, -0.068, 1.849, 0.231, 0.161, 0.072, 0.016, 0.005, 2)
    g.rod(iron, (0, -0.148, 1.852), (0, -0.164, 1.852), 0.032, 14, flat_caps=True)
    g.rod(brass, (0, -0.19, 1.852), (0, -0.198, 1.852), 0.017, 6, flat_caps=True)
    g.rod(brass, (0, -0.19, 1.852), (0, -0.124, 1.852), 0.022, 12)
    for j in range(6):
        # Sloped enamel pans rest on the top of the 74 mm easel shelf.
        x = (j - 3) * 0.114
        rings = [
            [(x + u, -0.221 + v, z) for u, v in arc_rect(w, d, 0.008, 1)]
            for z, w, d in ((0.743, 0.064, 0.031), (0.775, 0.071, 0.035), (0.774, 0.062, 0.027))
        ]
        g.skin(porcelain, rings, smooth=False, caps=False)
        g.add(porcelain, rings[0], [tuple(reversed(range(8)))])
        g.add(palette[j], rings[-1], [tuple(range(8))])
    return g


def sewing():
    g = Detail()
    g.rounded(porcelain, 0, 0, 0.034, 0.567, 0.244, 0.067, 0.024, 0.008)
    g.rounded(porcelain, 0.195, 0, 0.203, 0.169, 0.208, 0.383, 0.028, 0.023)
    g.rounded(porcelain, 0, 0, 0.372, 0.548, 0.217, 0.167, 0.037, 0.024)
    g.rounded(porcelain, -0.207, 0, 0.286, 0.128, 0.169, 0.142, 0.026, 0.012)
    g.rod(zinc, (-0.204, 0, 0.221), (-0.204, 0, 0.078), 0.006)
    g.box(chrome, -0.208, -0.031, 0.082, 0.034, 0.055, 0.008)
    g.rod(iron, (0.268, 0, 0.323), (0.306, 0, 0.323), 0.065, 22)
    for i in range(2):
        g.rod(
            chrome,
            (0.089 + i * 0.079, -0.11, 0.359),
            (0.089 + i * 0.079, -0.126, 0.359),
            0.022,
            16,
        )
    # Bobbin flanges, enamel stitch selector, graduations and needle plate.
    g.turn(rose, 0.116, 0, [(0.453, 0.029), (0.544, 0.029)], 24)
    for z in (0.458, 0.544):
        g.turn(
            porcelain, 0.116, 0, [(z - 0.005, 0.036), (z, 0.036), (z + 0.001, 0.033)]
        )
    g.rod(chrome, (0.116, 0, 0.541), (0.116, 0, 0.557), 0.006)
    g.rounded(zinc, -0.198, -0.014, 0.068, 0.123, 0.154, 0.0024, 0.009, 0.0007)
    for j in range(5):
        g.box(iron, -0.182 + 0.009 * j, -0.022, 0.0694, 0.0008, 0.096, 0.0003)
    for x in (0.089, 0.168):
        g.rod(spruce, (x, -0.126, 0.359), (x, -0.129, 0.359), 0.018, 24)
        for j in range(13):
            a = pi * (j / 10 - 0.1)
            g.rod(
                iron,
                (x + 0.026 * cos(a), -0.109, 0.359 + 0.026 * sin(a)),
                (x + 0.031 * cos(a), -0.109, 0.359 + 0.031 * sin(a)),
                0.001,
                6,
            )
        g.box(pearl, x, -0.129, 0.37, 0.0024, 0.001, 0.011)
    g.rod(iron, (0.025, -0.106, 0.383), (0.025, -0.114, 0.383), 0.006)
    g.rod(rose, (0.025, -0.114, 0.383), (0.025, -0.115, 0.383), 0.0045)
    g.pipe(
        rose,
        [
            (0.116, 0, 0.531),
            (-0.136, 0, 0.47),
            (-0.202, -0.049, 0.29),
            (-0.204, 0, 0.086),
        ],
        0.0012,
        5,
    )
    g.sign(spruce, "Tracen", -0.111, -0.111, 0.376, 0.135, 0.037)
    for j in range(3):
        g.rounded(
            palette[j + 2],
            0.569,
            0.024,
            0.017 + 0.03 * j,
            0.372,
            0.563,
            0.031,
            0.015,
            0.008,
            3,
        )
    return g


def tailor(r, uniform):
    for x in [-1.797, 1.598]:
        for y in [-2.541, 0.066] if not uniform else [-1.511]:
            r.place("Worktable", trestle, x, y, 0.009, key="trestle")
            r.place("Singer and folded cloth", sewing, x, y, 0.777, key="needle")
            r.place(
                "Adjustable stool", stool, x, y - 0.747, 0.009, -0.053 * x, key="seat"
            )
    for j in range(3):
        g = Detail()
        g.box(pecan, 0, 0.22, 1.084, 1.908, 0.055, 2.141)
        for s in [-1, 1]:
            g.box(honey, s * 0.911, 0, 1.114, 0.075, 0.559, 2.223)
        for i in range(5):
            g.box(birch, 0, 0, 0.272 + 0.457 * i, 1.821, 0.554, 0.057)
        for i in range(4):
            for u in [-1, 1]:
                for k in range(5):
                    g.rounded(
                        palette[(j + i + k // 2 + (u + 1) * 2) % 12],
                        u * 0.412,
                        -0.026,
                        0.337 + 0.457 * i + 0.068 * k,
                        0.741,
                        0.419,
                        0.069,
                        0.026,
                        0.018,
                        2,
                    )
        r.place("Cloth by colour", g, (j - 1) * 2.02, 4.751, key=("tailor", j))
    for x in [-1.796, 1.764]:
        g = Detail()
        for s in [-1, 1]:
            g.rod(chrome, (s * 1.217, 0, 0.05), (s * 1.217, 0, 2.032), 0.02)
            g.rod(chrome, (s * 1.217, -0.397, 0.069), (s * 1.217, 0.397, 0.069), 0.023)
            for a in (-1, 1):
                g.ell(iron, s * 1.217, a * 0.349, 0.041, 0.046, 0.029, 0.041, 6)
        g.rod(brass, (-1.24, 0, 2), (1.24, 0, 2), 0.021)
        for j in range(13):
            xx = (j - 6) * 0.176
            m = palette[(j // 3 + (5 if x > 0 else 0)) % 12]
            g.rod(chrome, (xx, -0.011, 1.778), (xx, 0.014, 2.024), 0.006)
            g.rod(birch, (xx, -0.247, 1.711), (xx, 0, 1.821), 0.011)
            g.rod(birch, (xx, 0.247, 1.711), (xx, 0, 1.821), 0.011)
            g.skin(
                m,
                [
                    [
                        (
                            xx + w * cos(t) + 0.012 * sin(6 * t + z * 3),
                            d * sin(t),
                            z + 0.023 * cos(3 * t),
                        )
                        for t in [tau * k / 24 for k in range(24)]
                    ]
                    for w, d, z in [
                        (0.081, 0.296, 0.762),
                        (0.069, 0.246, 1.083),
                        (0.059, 0.196, 1.236),
                        (0.071, 0.256, 1.689),
                        (0.046, 0.086, 1.821),
                    ]
                ],
            )
            g.rod(gold, (xx, -0.256, 1.676), (xx, -0.289, 1.272), 0.003)
        r.place("Uniforms   /   wheeled rail", g, x, 2.174)
    r.place(
        "Tailoring mirror",
        dressing_mirror,
        3.491,
        -0.266,
        0,
        -pi / 2,
        key="looking-glass",
    )


def dressing_mirror():
    g = Detail()
    g.face(pecan, 0, 0, 1.346, 1.326, 2.413, 0.097, 0.149)
    g.face(brass, 0, -0.054, 1.346, 1.226, 2.311, 0.024, 0.141)
    g.face(mirror, 0, -0.069, 1.346, 1.194, 2.278, 0.012, 0.12)
    for s in (-1, 1):
        g.box(pecan, s * 0.538, 0, 0.104, 0.073, 0.588, 0.207)
    return g
