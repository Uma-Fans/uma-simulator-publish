"""Bell and mounting hardware, cornice and gutters."""

from math import cos, pi, sin, tau

from craft import (
    Mesh,
    bronze,
    gold,
    iron,
    ivory,
    navy,
    oak,
    seam,
    shade,
    sill,
    teak,
    trim,
)
from school_roofs.fittings import (
    beech,
    bend,
    brushed,
    crown,
    edging,
    gabion,
    patina,
    rope,
    torus,
    turn_group,
    unit,
    weathered,
)


def library_dial(g):
    """Fit a north-facing dial between the mansard aprons. Leave the crest to the south."""
    sides = 64
    h = 22.39
    # The canted cast drum seats against the 2.145 in 2.96 roof pitch.
    # Its rim leans back only 10 degrees so the hands read from the paths below.
    foot = []
    for i in range(sides):
        a = i * tau / sides
        u, v = 1.268 * cos(a), 1.268 * sin(a)
        foot.append((-u, 5.31 - (h + v - 20.91) * 2.145 / 2.96 - 0.015, h + v))
    g.add(navy, foot + [(x, 5.055 - (z - h) * 0.178, z) for x, _, z in foot], [
        (i, (i + 1) % sides, (i + 1) % sides + sides, i + sides) for i in range(sides)
    ], True)
    start = len(g.v)
    g.turn(bronze, 0, 0, [(0, 1.268), (0.044, 1.308), (0.094, 1.308), (0.123, 1.276),
                         (0.123, 1.171), (0.072, 1.129)], sides, caps=(False, False))
    g.turn(gold, 0, 0, [(0.123, 1.258), (0.147, 1.245), (0.15, 1.224), (0.123, 1.208)],
           sides, caps=(False, False))
    # Radial triangles keep the face planar with no buried rear surface.
    g.add(ivory, [(0, 0, 0.072)] + [(1.129 * cos(i * tau / sides), 1.129 * sin(i * tau / sides), 0.072)
                                    for i in range(sides)],
          [(0, i + 1, (i + 1) % sides + 1) for i in range(sides)])
    for i in range(60):
        a = tau * i / 60
        major = i % 5 == 0
        radius = 0.983 if major else 1.056
        g.box(navy, radius * cos(a), radius * sin(a), 0.086,
              0.193 if major else 0.059, 0.079 if major else 0.024, 0.028, a)
        if major:
            g.box(gold, radius * cos(a), radius * sin(a), 0.106, 0.136, 0.02, 0.012, a)
    # Static 10:10, with the shorter hand advanced by one sixth of an hour.
    for fraction, reach, width, level in ((61 / 72, 0.72, 0.101, 0.14), (10 / 60, 0.99, 0.063, 0.19)):
        a = fraction * tau
        outline = ((0, -0.281), (0.71, -0.201), (0.4, 0.39), (1, 0.64),
                   (0, 1), (-1, 0.64), (-0.4, 0.39), (-0.71, -0.201))
        g.add(navy, [
            (u * width * cos(a) + v * reach * sin(a), v * reach * cos(a) - u * width * sin(a), z)
            for z in (level, level + 0.035) for u, v in outline
        ], [tuple(reversed(range(8))), tuple(range(8, 16))] + [
            (i, (i + 1) % 8, (i + 1) % 8 + 8, i + 8) for i in range(8)
        ])
        g.turn(gold, 0.636 * reach * sin(a), 0.636 * reach * cos(a),
               [(level + 0.035, 0.47 * width), (level + 0.047, 0.36 * width)], 12, flat_caps=True)
    g.turn(bronze, 0, 0, [(0.072, 0.07), (0.232, 0.07), (0.243, 0.112)], 24, caps=(False, False))
    g.turn(gold, 0, 0, [(0.243, 0.112), (0.272, 0.094), (0.292, 0.041)], 24, flat_caps=True)
    g.v[start:] = [(-x, 5.055 - y * 0.178 + depth, h + y) for x, y, depth in g.v[start:]]


def louvres(g):
    """Open sound path above three sloping, folded copper rain baffles."""
    for side in (-1, 1):
        g.box(oak, side * 1.875, -2.635, 24.527, 0.149, 0.237, 0.641)
        g.box(bronze, side * 1.875, -2.636, 24.865, 0.161, 0.245, 0.042)
        g.rod(brushed, (side * 1.875, -2.749, 24.748), (side * 1.875, -2.772, 24.748),
              0.029, 8, flat_caps=True)
    for i in range(3):
        z = 24.308 + 0.179 * i
        profile = [(-2.853, -0.031), (-2.825, -0.031), (-2.825, -0.008),
                   (-2.434, 0.106), (-2.442, 0.133), (-2.853, 0.013)]
        g.add(patina, [(x, y, z + v) for x in (-1.811, 1.811) for y, v in profile],
              [(j, (j+1) % 6, (j+1) % 6 + 6, j+6) for j in range(6)]
              + [tuple(reversed(range(6))), tuple(range(6, 12))])
        g.rod(bronze, (-1.811, -2.852, z), (1.811, -2.852, z), 0.017, 8, flat_caps=True)
    # Mitred ogee at the foot of the lantern. Close the loop with the
    # neighbouring runs, without a second face on either diagonal.
    section = [(3.263, 27.296), (3.343, 27.348), (3.368, 27.386),
               (3.371, 27.412), (3.387, 27.437), (3.419, 27.46)]
    n = len(section)
    g.add(trim, [(s * r, -r, z) for s in (-1, 1) for r, z in section],
          [(j, j+n, j+n+1, j+1) for j in range(n-1)], True)


def finial(g):
    """A swept copper boot and fluted ferrule at the hip seam junction."""
    g.turn(patina, 0, 0, [(33.337, 0.488), (33.421, 0.429),
           (33.428, 0.401), (33.6, 0.257), (33.662, 0.234),
           (33.689, 0.198)], 32, caps=(False, False))
    torus(g, bronze, 0, 0, 33.438, 0.398, 0.018)
    for i in range(12):
        a = tau * i / 12
        g.rod(gold, (0.394 * cos(a), 0.394 * sin(a), 33.443),
              (0.225 * cos(a), 0.225 * sin(a), 33.675), 0.015, 8, 0.009, flat_caps=True)
    for s in (-1, 1):
        g.turn(bronze, 0.692 * s, 0, [(35.47, 0.098), (35.50, 0.109),
               (35.53, 0.078), (35.55, 0.047)], 16, flat_caps=True)
        g.ell(gold, 0.692 * s, 0, 35.585, 0.073, 0.073, 0.078, 12)


def bell_mount():
    """Frame the existing yoke in oak. Leave the lower half of each arch open."""
    g = Mesh()
    for s in (-1, 1):
        x = s * 1.755
        g.box(teak, x, 0, 26.833, 0.249, 4.378, 0.313)
        g.box(oak, x, 0, 26.652, 0.274, 4.264, 0.068)
        for t in (-1, 1):
            y = t * 2.021
            g.box(iron, x, y, 26.791, 0.297, 0.303, 0.347)
            g.box(bronze, x, y, 26.578, 0.309, 0.187, 0.078)
            g.rod(iron, (x, y, 26.596), (x, sin(t) * 1.703, 26.387), 0.044)
            g.rod(teak, (x, t * 1.194, 26.721), (x, t * 2.181, 26.262), 0.107, 8)
            for d in (-0.058, 0.058):
                g.rod(brushed, (x - 0.169, y + d, 26.804), (x + 0.167, y + d, 26.804), 0.026, 6)
        g.rod(iron, (x - 0.213, 0, 26.744), (x + 0.213, 0, 26.744), 0.196, 20)
        g.rod(bronze, (x - 0.23, 0, 26.744), (x + 0.23, 0, 26.744), 0.142, 24)
        g.rod(brushed, (x - 0.286, 0, 26.744), (x + 0.286, 0, 26.744), 0.053, 10)
        for u in (0.46, 0.924):
            g.box(iron, s * u, 0, 26.74, 0.084, 0.495, 0.382)
            for y in (-0.263, 0.263):
                g.rod(bronze, (s * u, y * 0.815, 26.74), (s * u, y, 26.74), 0.044, 8)
        # Curved bronze suspension ears at the crown of the bell.
        for y in (-0.135, 0.135):
            bend(
                g,
                bronze,
                [(s * 0.152, y, 26.405), (s * 0.298, y, 26.487), (s * 0.331, y, 26.643), (s * 0.285, y, 26.757)],
                0.054,
                12,
            )
            g.rod(gold, (s * 0.275, y, 26.567), (s * 0.364, y, 26.567), 0.074, 10)
    # Clad all four piers once. The masonry of adjacent arcade returns shares
    # its outside faces, so each pilaster has a single continuous stone jacket.
    for s in (-1, 1):
        for t in (-1, 1):
            x, y = 2.45 * s, 2.45 * t
            g.box(ivory, x, y, 25.762, 1.014, 1.014, 3.134)
            for z, w, h, m in [
                (24.44, 1.358, 0.278, ivory),
                (24.68, 1.173, 0.188, trim),
                (26.97, 1.15, 0.184, trim),
                (27.19, 1.388, 0.263, ivory),
            ]:
                g.box(m, x, y, z, w, w, h)
            g.box(teak, s * 1.937, t * 2.106, 26.469, 0.582, 0.316, 0.241)
            g.box(iron, s * 1.894, t * 2.103, 26.328, 0.428, 0.331, 0.045)
            g.rod(bronze, (s * 1.855, t * 1.941, 26.455), (s * 1.855, t * 1.882, 26.455), 0.039)
    # Align the wheel and gudgeons on a single shaft. Keep the upper rope
    # groove clear of the underside of the lantern roof at Z 27.295.
    start = len(g.v)
    for t in (-1, 1):
        torus(g, teak, 0, 0, 0.048 * t, 0.464, 0.035, 52)
    torus(g, bronze, 0, 0, 0, 0.453, 0.032, 52)
    for j in range(10):
        u, v = cos(j * tau / 10), sin(j * tau / 10)
        g.rod(oak, (0.157 * u, 0.157 * v, 0), (0.462 * u, 0.462 * v, 0), 0.025, 8)
        g.rod(bronze, (0.464 * u, 0.464 * v, -0.094), (0.464 * u, 0.464 * v, 0.094), 0.011, 8)
        g.rod(iron, (0.115 * u, 0.115 * v, -0.197), (0.115 * u, 0.115 * v, 0.197), 0.012, 6)
    g.turn(iron, 0, 0, [(-0.218, 0.145), (-0.136, 0.183), (0.136, 0.183), (0.218, 0.145)], 24)
    g.turn(bronze, 0, 0, [(-0.237, 0.062), (0.237, 0.062)], 16)
    turn_group(g, start, (1.327, 0, 26.744), (0, pi / 2, 0))
    # Hemp drapes over the upper half of the winding wheel. Both descending
    # parts have a narrow twined tracer and pass through brass floor collars.
    bend(g, rope, [(1.327, 0.501 * cos(i * pi / 32), 26.744 + 0.501 * sin(i * pi / 32)) for i in range(33)], 0.021)
    for t in (-1, 1):
        y = t * 0.501
        g.rod(rope, (1.327, y, 26.744), (1.327, y, 24.252), 0.021, 10)
        bend(
            g,
            beech,
            [(1.327 + 0.019 * sin(i * pi / 3), y + 0.019 * cos(i * pi / 3), 24.277 + i * 0.01) for i in range(247)],
            0.0033,
            5,
        )
        g.turn(iron, 1.327, y, [(24.239, 0.083), (24.261, 0.079), (24.278, 0.042)], 16)
        torus(g, bronze, 1.327, y, 24.278, 0.042, 0.006, 16)
        for j in range(4):
            g.turn(
                brushed,
                1.327 + 0.059 * sin(j * pi / 2),
                y + 0.059 * cos(j * pi / 2),
                [(24.26, 0.007), (24.272, 0.007)],
                6,
            )
    # Hand-set rosettes on the sound bow and pierced heel studs in the roof finial.
    for i in range(18):
        a = tau * i / 18
        x, y = cos(a), sin(a)
        g.rod(gold, (x * 0.806, y * 0.806, 25.356), (x * 0.884, y * 0.884, 25.356), 0.041, 10)
        g.rod(bronze, (x * 0.881, y * 0.881, 25.356), (x * 0.889, y * 0.889, 25.356), 0.019, 10)
    for i in range(9):
        a = pi + i * pi / 8
        x = 0.697 * cos(a)
        z = 34.92 + 0.723 * sin(a)
        g.rod(bronze, (x, -0.128, z), (x, 0.128, z), 0.046, 12)
        g.rod(iron, (x, -0.135, z), (x, 0.135, z), 0.024, 10)
    torus(g, bronze, 0, 0, 33.847, 0.217, 0.033)
    finial(g)
    library_dial(g)
    g.finish("Bell   /   gudgeons, suspension ears, oak wheel and rope", crown, (0, 119, 0))

    def trimmings(g):
        louvres(g)
        for i in range(-10, 11):
            x = i * 0.481
            g.box(ivory, x, -4.915, 20.531, 0.192, 0.477, 0.169)
            g.box(shade, x, -4.973, 20.441, 0.158, 0.301, 0.048)
        for i in range(-7, 8):
            g.box(ivory, 0.418 * i, -3.066, 27.303, 0.151, 0.372, 0.141)
        for x in (-2, 0, 2):
            g.arch(ivory, x, -4.795, 19.103, 0.726, 0.77, 0.071, 0.118, 20)
            g.box(ivory, x, -4.859, 19.925, 0.176, 0.124, 0.211)
            g.box(shade, x, -4.839, 16.811, 1.673, 0.194, 0.094)
            for t in (-1, 1):
                g.box(ivory, x + 0.747 * t, -4.797, 17.982, 0.081, 0.123, 2.256)
        for s in (-1, 1):
            g.box(shade, 2.45 * s, -2.958, 25.723, 0.707, 0.019, 1.772)
            g.box(ivory, 2.45 * s, -2.976, 25.721, 0.588, 0.041, 1.609)
            for dz in (24.743, 26.911):
                g.box(weathered, s * 2.45, -2.463, dz, 1.064, 1.051, 0.039)
            for z in (17.035, 19.784):
                g.box(ivory, s * 4.416, -4.865, z, 0.624, 0.19, 0.148)
        for a in range(15):
            g.arch(
                trim, 0, -2.972, 25.797, 1.931, 1.261, 0.11, 0.093, 3, a * pi / 15 + 0.009, (a + 1) * pi / 15 - 0.009
            )
        g.frustum(ivory, 0, -2.959, 26.952, 27.273, 0.221, 0.191, 0.305, 0.212)
        # The four runs share an origin. Cut both ends of each course on
        # the radial bisectors, including the wider lower apron.
        for metal, y, z, depth, height in (
            (navy, -3.441, 27.694, 0.083, 0.047),
            (seam, -3.505, 27.785, 0.081, 0.059),
            (weathered, -5.32, 20.857, 0.132, 0.089),
        ):
            g.box(metal, 0, y, z, -2*y, depth, height)
            g.v[-8:] = [((-v if x > 0 else v), v, h) for x, v, h in g.v[-8:]]
        for i in range(-8, 9):
            g.box(brushed, i * 0.611, -5.392, 20.856, 0.055, 0.033, 0.141)
        for s in (-1, 1):
            g.box(weathered, s * 4.163, -5.347, 20.71, 0.265, 0.183, 0.317)
            g.rod(patina, (s * 4.163, -5.367, 20.583), (s * 4.163, -4.845, 20.217), 0.041)
            g.rod(patina, (s * 4.163, -4.845, 20.217), (s * 4.163, -4.845, 16.356), 0.041)
            for j in range(4):
                g.turn(bronze, s * 4.163, -4.845, [(16.753 + j, 0.053), (16.811 + j, 0.053)], 12)

    for i in range(4):
        unit(
            crown,
            "arcade",
            "Lantern   /   keystones, dentils and rain heads",
            (0, 119, 0),
            i * pi / 2,
            trimmings,
            0.005,
        )


def cornices():
    def gutter(g, turn):
        # Open folded trough with rolled lip, saddle brackets and soldered seams.
        g.box(weathered, 0, -0.633, -0.163, 5.989, 0.236, 0.037)
        g.box(iron, 0, -0.633, -0.139, 5.991, 0.201, 0.013)
        for u in (-0.736, -0.539):
            g.box(weathered, 0, u, -0.086, 5.992, 0.025, 0.149)
            g.rod(brushed, (-2.996, u, -0.013), (2.996, u, -0.013), 0.022)
        # At re-entrant corners cut the trough, liner, standing seams
        # and round lips together. Keep the last saddle clear of the valley.
        if turn:
            g.v[:] = [(turn * (3 + y) if x * turn > 2.9 else x, y, z) for x, y, z in g.v]
        for i in range(8):
            x = (i - 3.5) * 0.75
            if x * turn > 2.2:
                continue
            g.box(patina, x, -0.586, -0.182, 0.043, 0.377, 0.028)
            g.box(patina, x, -0.752, -0.108, 0.043, 0.024, 0.153)
            g.rod(bronze, (x, -0.759, -0.124), (x, -0.772, -0.124), 0.012, 8)
        for i in range(12):
            x = (i - 5.5) * 0.5
            g.box(ivory, x, -0.379, -0.342, 0.109, 0.242, 0.14)
        for side in (-1, 1):
            if side == turn:
                continue
            g.box(seam, side * 2.969, -0.747, -0.101, 0.048, 0.011, 0.122)
            g.box(patina, side * 2.991, -0.633, -0.099, 0.012, 0.217, 0.111)

    def spout(g):
        z = -0.219
        g.frustum(patina, 0, -0.579, z - 0.315, z + 0.061, 0.146, 0.153, 0.354, 0.353)
        g.box(bronze, 0, -0.583, z + 0.028, 0.39, 0.367, 0.064)
        bend(
            g,
            patina,
            [
                (0, -0.575, z - 0.303),
                (0, -0.396, -0.789),
                (0, -0.396, -9.527),
                (0, -1.109, -10.098),
                (0, -1.109, -10.342),
                (0, -0.402, -10.639),
                (0, -0.402, -13.812),
                (0, -0.659, -14.095),
            ],
            0.061,
            12,
        )
        for h in (-1, -2.3, -4.6, -6.1, -7.9, -9.3, -10.9, -12.51, -13.354):
            g.turn(weathered, 0, -0.397, [(h - 0.044, 0.079), (h + 0.044, 0.079)], 12)
            g.box(iron, 0, -0.238, h, 0.078, 0.326, 0.039)
            for sign in (-1, 1):
                g.box(bronze, sign * 0.073, -0.402, h, 0.065, 0.029, 0.056)
                g.rod(brushed, (sign * 0.091, -0.379, h), (sign * 0.091, -0.428, h), 0.012, 6)
        g.box(sill, 0, -0.602, -14.141, 0.513, 0.548, 0.056)
        for j in range(8):
            g.box(gabion, (j - 3.5) * 0.051, -0.608, -14.108, 0.026, 0.448, 0.017)

    def run(x, y, angle, n, h, outlets, elbow=0):
        for i in range(n):
            u = 6 * i + 3
            turn = elbow if i == (0 if elbow < 0 else n-1) else 0
            unit(
                edging,
                ("gutter", turn),
                "Eaves   /   six-metre folded gutter and brackets",
                (x + cos(angle) * u, y + sin(angle) * u, h),
                angle,
                lambda g, turn=turn: gutter(g, turn),
            )
        for u in outlets:
            unit(
                edging,
                "spout",
                "Drainage   /   copper hopper and downpipe",
                (x + cos(angle) * u, y + sin(angle) * u, h),
                angle,
                spout,
            )

    for sign in (-1, 1):
        run(18.4 if sign == 1 else -36.4, 116, 0, 3, 14.196, (0.66, 17.34))
        run(36.4 if sign == 1 else -6.4, 134, pi, 5, 14.196, (0.661, 17.339, 29.34), elbow=sign)
        run(sign * 36.4, 116 if sign == 1 else 134, sign * pi / 2, 3, 14.196, (6.636, 12.641))
        run(6.4 if sign == 1 else -18.4, 114, 0, 2, 14.996, ())
        run(sign * 6.4, 134 if sign == 1 else 158, sign * pi / 2, 4, 14.196, (5.33, 18.67), elbow=-sign)
    run(6, 158, pi, 2, 14.196, (0.677, 11.329))
    # Open edge joints at terrace corners are covered with one cap flashing each.
    g = Mesh()
    for x, y, w, d, h in (
        (-27.4, 125, 18, 18, 13.82),
        (27.4, 125, 18, 18, 13.82),
        (0, 146, 12.8, 24, 13.79),
        (0, 123.48, 12.8, 20.99, 14.95),
    ):
        for sx in (-1, 1):
            for sy in (-1, 1):
                X = x + sx * (w / 2 - 0.193)
                Y = y + sy * (d / 2 - 0.193)
                g.box(weathered, X, Y, h + 0.857, 0.417, 0.422, 0.029)
                g.box(brushed, X, Y, h + 0.873, 0.173, 0.174, 0.014)
                for a in (-0.059, 0.059):
                    for b in (-0.058, 0.058):
                        g.turn(iron, X + a, Y + b, [(h + 0.878, 0.009), (h + 0.886, 0.009)], 6)
    g.finish("Parapets   /   folded corners", edging)
