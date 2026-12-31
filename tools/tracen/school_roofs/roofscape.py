"""Additive roof fittings for the central school, with a garden on the west wing.

The parapets, primary copper skins, bell and east stair pavilion are part of school.
The furniture, tiling, utility runs and bell fittings are individually isolatable."""

from math import cos, pi, sin, tau

from craft import (
    Mesh,
    brick,
    bronze,
    bulb,
    glass,
    gold,
    iron,
    ivory,
    lamp,
    oak,
    seam,
    shade,
    teak,
    trim,
)
from school_roofs.bell import bell_mount, cornices
from school_roofs.fittings import (
    beech,
    bend,
    blue,
    brushed,
    canvas,
    felt,
    gabion,
    greens,
    lacquer,
    letters,
    petals,
    plants,
    rng,
    soil,
    terrace,
    torus,
    turn_group,
    unit,
    weathered,
)
from school_roofs.utilities import utility, walk


def planting():
    """Build compact wind-shaped shrubs and individual blossoms for the boxes."""

    def shrub(g, variant):
        for j in range(16):
            a = j * 2.4
            h = rng.uniform(0.334, 0.69)
            r = rng.uniform(0.087, 0.278)
            x, y = cos(a) * r, sin(a) * r
            g.rod(greens[0], (0, 0, -0.047), (x, y, h), 0.007, 5, 0.003)
            for n in range(9):
                f = 0.16 + n * 0.098
                t = a + 2.31 * n
                length = rng.uniform(0.066, 0.129)
                u, v = cos(t) * length, sin(t) * length
                g.add(
                    greens[(j + n) % 4],
                    [
                        (x * f, y * f, h * f),
                        (x * f + u * 0.47 + v * 0.268, y * f + v * 0.47 - u * 0.268, h * f + 0.061),
                        (x * f + u, y * f + v, h * f + 0.049),
                        (x * f + u * 0.47 - v * 0.26, y * f + v * 0.47 + u * 0.26, h * f + 0.062),
                        (x * f + 0.54 * u, y * f + 0.54 * v, h * f + 0.033),
                    ],
                    [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)],
                    True,
                )
            if j % 2:
                for i in range(6):
                    s = i * pi / 3
                    g.ell(petals[variant], x + 0.021 * cos(s), y + 0.021 * sin(s), h, 0.021, 0.018, 0.014, 6)
                g.ell(gold, x, y, h + 0.011, 0.014, 0.014, 0.013, 6)

    def box(g):
        g.box(iron, 0, 0, 0.078, 2.103, 0.458, 0.151)
        g.frustum(ivory, 0, 0, 0.132, 0.526, 2.107, 0.464, 2.195, 0.611)
        g.box(shade, 0, 0, 0.536, 2.23, 0.626, 0.067)
        g.box(soil, 0, 0, 0.564, 2.108, 0.549, 0.038)
        for s in (-1, 1):
            g.box(weathered, 0, 0.318 * s, 0.534, 2.184, 0.014, 0.039)
            for x in (-0.958, 0.958):
                g.rod(bronze, (x, s * 0.32, 0.535), (x, s * 0.332, 0.535), 0.015, 8)

    for i, (x, y, ang) in enumerate(
        [
            *[(x, 119.527 + j * 2.397, pi / 2) for x in (-35.135, -19.596) for j in range(3)],
            *[(x, 117.274, 0) for x in (-32.47, -29.87, -24.93, -22.33)],
            *[(x, 126.773, 0) for x in (-32.31, -29.97, -24.83, -22.49)],
        ]
    ):
        unit(plants, "planter", "Garden   /   flared stone box", (x, y, 13.897), ang, box, 0.007)
        for j in range(5):
            t = (i + j // 3) % 3
            offset = (j - 2) * 0.406
            unit(
                plants,
                ("bush", t),
                "Garden   /   mixed herbs and flowers",
                (x + offset * cos(ang), y + offset * sin(ang), 14.48),
                rng.uniform(0, tau),
                lambda g, t=t: shrub(g, t),
            )

    def bay(g):
        g.turn(shade, 0, 0, [(0, 0.302), (0.073, 0.316), (0.533, 0.436), (0.611, 0.449), (0.638, 0.444)], 24)
        g.turn(soil, 0, 0, [(0.626, 0.398), (0.649, 0.397)], 24)
        g.turn(teak, 0, 0, [(0.577, 0.061), (1.41, 0.043), (1.913, 0.014)], 10)
        for j in range(29):
            r = rng.uniform(0.225, 0.566)
            h = rng.uniform(1.701, 2.373) - 0.311 * r
            t = j * 2.39
            x, y = r * cos(t), r * sin(t)
            g.rod(beech, (0, 0, 1.151 + j * 0.016), (x, y, h), 0.014, 6, 0.005)
            for i in range(25):
                az = i * 2.4
                length = rng.uniform(0.053, 0.319)
                v = length * cos(az)
                u = length * sin(az)
                s = rng.uniform(-0.076, 0.198)
                g.add(
                    greens[i % 4],
                    [
                        (x, y, h),
                        (x + 0.51 * v + 0.227 * u, y + 0.51 * u - 0.227 * v, h + 0.087 + s * 0.5),
                        (x + v, y + u, h + s),
                        (x + 0.51 * v - 0.227 * u, y + 0.51 * u + 0.227 * v, h + 0.087 + s * 0.5),
                        (x + v * 0.47, y + u * 0.47, h + 0.036 + s * 0.5),
                    ],
                    [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)],
                    True,
                )

    for i, (x, y) in enumerate([(-34.931, 117.354), (-19.897, 117.359), (-34.974, 126.711), (-19.831, 126.711)]):
        unit(plants, "bay", "Garden   /   potted bay tree", (x, y, 13.897), 1.24 * i, bay)


def glass_post(g, x, y, along_x):
    """Clamp a glass screen to its stanchion just below the weather rail."""
    g.turn(iron, x, y, [(13.889, 0.062), (14.696, 0.053), (14.732, 0.029), (15.152, 0.029)],
           12, flat_caps=True)
    g.turn(brushed, x, y, [(14.685, 0.054), (14.69, 0.059), (14.703, 0.059),
                           (14.726, 0.039), (14.733, 0.034)], 12, flat_caps=True)
    g.turn(bronze, x, y, [(15.083, 0.03), (15.088, 0.036), (15.116, 0.036),
                          (15.132, 0.042), (15.14, 0.042)], 12, flat_caps=True)
    # Each split shoe grips the pane between two insulated jaws.
    for h in (14.809, 15.062):
        for side in (-1, 1):
            dx, dy = (0, side) if along_x else (side, 0)
            g.box(brushed, x + dx * 0.019, y + dy * 0.019, h,
                  0.116 if along_x else 0.016, 0.016 if along_x else 0.116, 0.042)
            g.rod(bronze, (x + dx * 0.027, y + dy * 0.027, h),
                  (x + dx * 0.036, y + dy * 0.036, h), 0.011, 8, 0.008, flat_caps=True)


def corner_clamps(g, x):
    """Fit both panes without overlapping the two perpendicular jaws."""
    side = 1 if x < -27.4 else -1
    base = (x, 116.772, 15.166)
    for dx, dy in ((side, 0), (0, 1)):
        def point(distance, offset=0, h=base[2], dx=dx, dy=dy):
            return x + distance * dx - offset * dy, base[1] + distance * dy + offset * dx, h

        g.rod(bronze, point(0.047), point(0.129), 0.052, 12, flat_caps=True)
        g.rod(brushed, point(0.117), point(0.136), 0.056, 12, flat_caps=True)
        for h in (14.809, 15.062):
            for sign in (-1, 1):
                g.box(
                    brushed, *point(0.115, sign * 0.019, h),
                    0.108 if dx else 0.018, 0.018 if dx else 0.108, 0.049,
                )
                g.rod(bronze, point(0.138, sign * 0.027, h), point(0.138, sign * 0.038, h), 0.012, 6)
    g.turn(brushed, x, base[1], [(14.689, 0.084), (14.708, 0.097), (14.733, 0.097),
                                (14.752, 0.083)], 16, flat_caps=True)


def furnishing():
    # The western roof retains the existing air-handling equipment. A permeable
    # timber screen separates the service area from the seating.
    g = Mesh()
    z = 13.897
    g.box(felt, -27.4, 122.108, z + 0.012, 14.781, 8.564, 0.029)
    for i in range(54):
        y = 117.928 + i * 0.158
        for j in range(4):
            x = -27.4 + (j - 1.5) * 3.676
            g.box(beech if (i + j) % 4 else oak, x, y, z + 0.047, 3.667, 0.151, 0.059)
            for t in (-1, 1):
                g.turn(weathered, x + 1.756 * t, y, [(z + 0.076, 0.0055), (z + 0.077, 0.0055)], 6)
    for s in (-1, 1):
        center = -27.4 + 4.729 * s
        for x in (center - 3.164, center, center + 3.164):
            g.box(iron, x, 127.364, z + 0.867, 0.102, 0.11, 1.726)
        for h in (0.204, 1.605):
            g.box(weathered, center, 127.364, z + h, 6.452, 0.126, 0.057)
        for i in range(48):
            x = center + (i - 23.5) * 0.132
            g.box(beech, x, 127.28, z + 0.944, 0.078, 0.161, 1.621, 0.262)
    for i in range(14):
        x = -35.499 + i * 1.251
        if 0 < i < 13:
            glass_post(g, x, 116.772, True)
        if i:
            g.box(glass, x - 0.6255, 116.772, 14.943, 1.215, 0.02, 0.363)
    g.rod(weathered, (-35.555, 116.772, 15.166), (-19.186, 116.772, 15.166), 0.043)
    for x in (-35.559, -19.186):
        # A single cast corner takes both panes and the rail elbow.
        g.turn(iron, x, 116.772, [(13.889, 0.093), (14.695, 0.083), (15.134, 0.083),
                                  (15.158, 0.055)], 16, flat_caps=True)
        g.rod(weathered, (x, 116.772, 15.166), (x, 133.286, 15.166), 0.041)
        for i in range(14):
            y = 116.821 + i * 1.253
            if i:
                glass_post(g, x, y, False)
                g.box(glass, x, y - 0.626, 14.929, 0.022, 1.203, 0.353)
    # Cast elbows at the front and return the exposed ends of the side rails.
    for x in (-35.559, -19.186):
        corner_clamps(g, x)
        g.ell(weathered, x, 116.772, 15.166, 0.063, 0.063, 0.063, 10)
        g.ell(weathered, x, 133.286, 15.166, 0.041, 0.041, 0.041, 10)
    # Standing seams wrap the copper parapet coping. The 18 m roof has
    # its cover strips centred 170 mm from the perimeter on all four sides.
    for side in (-1, 1):
        for j in range(-4, 5):
            x, y = -27.4 + 2 * j, 125 + 8.83 * side
            u, v = -27.4 + 8.83 * side, 125 + 2 * j
            # Each seam is a folded strap with two returns and no buried caps.
            profile = [
                (-0.167, 14.6175), (-0.159, 14.6175), (-0.159, 14.6655), (0.159, 14.6655),
                (0.159, 14.6175), (0.167, 14.6175), (0.167, 14.6745), (-0.167, 14.6745),
            ]
            g.polygon(brushed, [(u + d, z) for d, z in profile], v, 0.038)
            start = len(g.v)
            g.polygon(brushed, profile, 0, 0.038)
            turn_group(g, start, (x, y, 0), (0, 0, pi / 2))
    g.finish("West terrace   /   chestnut boards, wind screen and railings", terrace)

    g = Mesh()
    # Small west access enclosure aligned with the main pedestrian aisle.
    g.box(brick, 0, 0, 1.495, 2.773, 3.921, 2.99)
    for h, w, d, t, m in (
        (0.118, 2.937, 4.103, 0.228, shade),
        (2.966, 2.984, 4.149, 0.184, ivory),
        (3.097, 3.067, 4.225, 0.099, seam),
    ):
        g.box(m, 0, 0, h, w, d, t)
    for s in (-1, 1):
        for u in (-1, 1):
            g.box(ivory, s * 1.337, u * 1.913, 1.548, 0.174, 0.181, 2.787)
    g.box(iron, 0, 1.988, 1.841, 1.854, 0.104, 1.199)
    for j in range(13):
        g.box(weathered, 0, 2.054, 1.333 + 0.084 * j, 1.766, 0.037, 0.036)
    g.finish("West terrace   /   access enclosure", terrace, (-27.4, 130.515, z), bevel=0.007)
    unit(terrace, "door", "West terrace   /   glazed door", (-27.4, 128.556, z), 0)
    letters(terrace, "ROOF   02", (-27.4, 128.289, z + 2.789), 0.155)
    lamp("Terrace   /   stair light", terrace, (-27.4, 127.985, z + 2.713), 0, 49, (1, 0.8, 0.618), 0.39)

    # Pergola in two bays, with slotted plates, pinned knees and lanterns.
    g = Mesh()
    for s in (-1, 1):
        for t in (-1, 0, 1):
            x = s * 2.886
            y = t * 3.593
            g.box(bronze, x, y, 0.061, 0.252, 0.252, 0.122)
            g.box(beech, x, y, 1.287, 0.154, 0.154, 2.555)
            g.box(iron, x, y, 0.163, 0.193, 0.193, 0.169)
            g.box(iron, x, y, 2.368, 0.174, 0.174, 0.141)
            g.box(bronze, x, y, 2.58, 0.178, 0.167, 0.229)
            g.rod(brushed, (x - 0.103, y, 2.578), (x + 0.102, y, 2.578), 0.022, 8)
            start = len(g.v)
            g.box(beech, 0, 0, 0, 0.086, 0.108, 0.753)
            turn_group(g, start, (x - 0.261 * s, y, 2.273), (0, -0.783 * s, 0))
        g.box(beech, s * 2.886, 0, 2.691, 0.118, 7.734, 0.216)
    for t in (-1, 0, 1):
        g.box(beech, 0, t * 3.593, 2.601, 6.353, 0.186, 0.171)
        for s in (-1, 1):
            x = s * 1.227
            g.rod(iron, (x, t * 3.593, 2.53), (x, t * 3.593, 2.332), 0.009)
            g.turn(bronze, x, t * 3.593, [(2.219, 0.176), (2.324, 0.057), (2.357, 0.042)], 16)
            g.ell(bulb, x, t * 3.593, 2.206, 0.081, 0.081, 0.084, 10)
    for i in range(32):
        y = (i - 15.5) * 0.245
        g.box(oak, 0, y, 2.852, 6.237, 0.076, 0.143)
        for s in (-1, 1):
            g.box(iron, s * 3.072, y, 2.853, 0.099, 0.09, 0.146)
    g.finish(
        "Reading terrace   /   two-bay pergola and pendant lamps", terrace, (-31.261, 122.082, 13.974), bevel=0.005
    )
    for y in (119.481, 124.75):
        lamp("Reading terrace   /   pergola", terrace, (-31.296, y, 16.011), 0, 116, (1, 0.831, 0.61), 2.42, "AREA")

    def chair(g):
        for s in (-1, 1):
            for t in (-1, 1):
                g.rod(lacquer, (s * 0.237, t * 0.224, 0.011), (s * 0.195, t * 0.175, 0.433), 0.019, 10)
                g.turn(gabion, s * 0.237, t * 0.224, [(0, 0.024), (0.033, 0.021)], 10)
            g.rod(lacquer, (s * 0.195, -0.171, 0.411), (s * 0.203, -0.239, 0.857), 0.018, 10)
            g.rod(lacquer, (s * 0.201, -0.22, 0.591), (s * 0.201, 0.147, 0.591), 0.016)
            g.rod(lacquer, (s * 0.201, 0.146, 0.591), (s * 0.201, 0.165, 0.417), 0.016)
            g.box(beech, s * 0.201, -0.039, 0.612, 0.053, 0.367, 0.027)
            g.rod(lacquer, (s * 0.184, -0.184, 0.416), (s * 0.184, 0.188, 0.416), 0.017)
        for j in range(6):
            for s in (-1, 1):
                g.turn(bronze, s * 0.184, (j - 2.5) * 0.069, [(0.459, 0.0065), (0.464, 0.0065)], 8)
            g.box(oak, 0, (j - 2.5) * 0.069, 0.447, 0.441, 0.064, 0.033)
        for i in range(3):
            z = 0.666 + i * 0.074
            for j in range(7):
                x = (j - 3) * 0.063
                g.box(beech, x, -0.248 + x * x * 0.765 - 0.146 * (z - 0.739), z, 0.063, 0.024, 0.064, 0.785 * 2 * x)
            for s in (-1, 1):
                g.rod(bronze, (s * 0.19, -0.241, z), (s * 0.19, -0.205, z), 0.009)
        g.rod(lacquer, (-0.213, 0.179, 0.417), (0.213, 0.179, 0.417), 0.023)
        g.rod(lacquer, (-0.213, -0.173, 0.417), (0.213, -0.173, 0.417), 0.023)

    def table(g, parasol):
        for s in (-1, 1):
            for t in (-1, 1):
                x = s * 0.643
                y = t * 0.331
                g.rod(lacquer, (x, y, 0.018), (x * 0.89, y * 0.82, 0.768), 0.031, 10)
                g.turn(iron, x, y, [(0, 0.039), (0.034, 0.036)], 12)
            g.box(lacquer, 0.571 * s, 0, 0.692, 0.066, 0.741, 0.099)
            g.box(lacquer, 0, 0.267 * s, 0.707, 1.149, 0.061, 0.079)
        for i in range(9):
            y = (i - 4) * 0.093
            if i == 4 and parasol:
                # Leave a square mortise in the centre plank. A gunmetal plate
                # covers its edges, with a circular aperture for the parasol.
                for t in (-1, 1):
                    g.box(beech, 0.42825 * t, 0, 0.773, 0.7665, 0.087, 0.053)
                rings = []
                for h, inner in ((0.797, False), (0.804, False), (0.804, True), (0.747, True)):
                    for j in range(32):
                        a = j * tau / 32
                        r = 0.04 if inner else 0.055 / max(abs(cos(a)), abs(sin(a)))
                        rings.append((r * cos(a), r * sin(a), h))
                faces = [
                    (k + j, k + (j + 1) % 32, k + (j + 1) % 32 + 32, k + j + 32)
                    for k in (0, 32, 64)
                    for j in range(32)
                ]
                g.add(bronze, rings, faces)
                torus(g, brushed, 0, 0, 0.805, 0.043, 0.003, 24)
            else:
                g.box(oak if i % 4 else beech, 0, y, 0.773, 1.623, 0.087, 0.053)
            for s in (-1, 1):
                g.turn(bronze, s * 0.586, y, [(0.799, 0.007), (0.802, 0.007)], 8)

    def tea(g):
        g.box(lacquer, 0, 0, 0.014, 0.447, 0.273, 0.027)
        g.box(canvas, 0, 0, 0.031, 0.414, 0.246, 0.009)
        for t in (-1, 1):
            g.box(lacquer, 0, t * 0.131, 0.032, 0.448, 0.011, 0.018)
            g.box(lacquer, t * 0.218, 0, 0.032, 0.011, 0.256, 0.018)
            g.rod(brushed, (t * 0.048, t * 0.094, 0.038), (t * 0.163, t * 0.094, 0.038), 0.0025)
            g.ell(brushed, t * 0.167, t * 0.094, 0.039, 0.017, 0.009, 0.003, 10)
        for i in range(2):
            h = 0.0355 + i * 0.011
            g.turn(beech, 0, 0, [(h, 0.034), (h + 0.002, 0.036), (h + 0.009, 0.036), (h + 0.011, 0.034)], 20)
            for j in range(7):
                u = (j + 0.5 * i) * tau / 7
                g.turn(teak, 0.023 * cos(u), 0.023 * sin(u), [(h + 0.01, 0.0025), (h + 0.0115, 0.0025)], 6)
        for s in (-1, 1):
            x = s * 0.117
            g.turn(trim, x, 0, [(0.035, 0.063), (0.047, 0.077), (0.049, 0.077), (0.048, 0.058)], 20)
            g.turn(
                canvas,
                x,
                0,
                [(0.048, 0.029), (0.052, 0.031), (0.126, 0.047), (0.133, 0.047), (0.133, 0.043), (0.122, 0.041)],
                24,
            )
            g.turn(teak, x, 0, [(0.123, 0.041), (0.124, 0.042)], 24)
            start = len(g.v)
            torus(g, trim, 0, 0, 0, 0.021, 0.005, 16)
            turn_group(g, start, (x + 0.045 * s, 0, 0.093), (pi / 2, 0, 0))

    def notes(g):
        for i, m in enumerate((lacquer, canvas, blue)):
            z = i * 0.037
            u = 0.119 * i
            g.box(m, 0, 0, z + 0.003, 0.269, 0.198, 0.006, u)
            g.box(canvas, 0, 0, z + 0.018, 0.256, 0.191, 0.024, u)
            g.box(m, 0, 0, z + 0.033, 0.269, 0.198, 0.006, u)
            g.box(m, 0.093 * sin(u), -0.093 * cos(u), z + 0.019, 0.269, 0.018, 0.037, u)
        g.box(gold, 0, 0, 0.1103, 0.13, 0.048, 0.001, 0.238)
        for i in (-1, 0, 1):
            g.box(blue, -i * 0.0025, i * 0.01, 0.111, 0.087 if i != 1 else 0.055, 0.004, 0.001, 0.238)
        g.box(blue, -0.042, 0.105, 0.023, 0.017, 0.054, 0.001, 0.19)
        g.rod(beech, (-0.114, -0.065, 0.115), (0.068, -0.045, 0.115), 0.0045, 6)
        g.rod(teak, (0.068, -0.045, 0.115), (0.085, -0.043, 0.115), 0.0045, 6, 0.0008)

    for x in (-32.706, -29.822, -24.985, -21.535):
        for i, y in enumerate((120.266, 123.965)):
            parasol = x > -27.4
            unit(
                terrace,
                ("table", parasol),
                "Garden   /   chestnut table",
                (x, y, 13.974),
                0,
                lambda g, parasol=parasol: table(g, parasol),
                0.003,
            )
            for s in (-1, 1):
                for t in (-1, 1):
                    seat = unit(
                        terrace,
                        "chair",
                        "Garden   /   bistro chair",
                        (x + s * 0.411, y + t * (0.816 + rng.uniform(-0.062, 0.09)), 13.974),
                        (pi if t > 0 else 0) + rng.uniform(-0.188, 0.149),
                        chair,
                        0.003,
                    )
                    # A single facet on the 3 mm oak arrises. The rounded
                    # metal sections still use their full radial profiles.
                    seat.modifiers["Edge highlights"].segments = 1
            if i == 0 or x > -24:
                unit(
                    terrace,
                    "tea",
                    "Garden   /   tea set",
                    (x + 0.322, y + 0.028, 14.774),
                    rng.uniform(-0.56, 0.54),
                    tea,
                )
            if i == 1 or x < -32:
                unit(
                    terrace,
                    "notes",
                    "Garden   /   reading pile",
                    (x - 0.375, y + 0.07, 14.774),
                    rng.uniform(-0.48, 0.31),
                    notes,
                )

    def umbrella(g):
        g.turn(iron, 0, 0, [(0, 0.27), (0.039, 0.27), (0.07, 0.175), (0.082, 0.075), (0.235, 0.062)], 24)
        g.turn(bronze, 0, 0, [(0.199, 0.066), (0.229, 0.066)], 20)
        g.rod(bronze, (0, -0.061, 0.213), (0, -0.096, 0.213), 0.008, 8)
        g.rod(iron, (-0.03, -0.096, 0.213), (0.03, -0.096, 0.213), 0.007, 8)
        g.turn(
            lacquer,
            0,
            0,
            [(0, 0.038), (1.794, 0.038), (1.816, 0.064), (1.967, 0.062), (2.001, 0.031), (2.813, 0.031)],
            16,
        )
        for i in range(12):
            pts = []
            for r, z in ((0.018, 2.826), (0.719, 2.704), (1.228, 2.437), (1.362, 2.24), (1.369, 2.166)):
                for j in range(5):
                    t = (i + j / 4) * pi / 6
                    pts.append((r * cos(t), r * sin(t), z - 0.046 * sin(j * pi / 4) * r / 1.36))
            m = blue if i % 2 else canvas
            g.add(m, pts, [(l + j, l + j + 5, l + j + 6, l + j + 1) for l in range(0, 20, 5) for j in range(4)], True)
            bend(g, brushed, [(0, 0, 2.801), pts[5], pts[10], pts[15]], 0.012)
            bend(g, brushed, [(0, 0, 1.881), pts[5]], 0.008)
            g.ell(bronze, *pts[5], 0.019, 0.019, 0.019, 6)
            bend(g, canvas, pts[-5:], 0.005, 5)
        g.turn(bronze, 0, 0, [(2.797, 0.09), (2.873, 0.076), (2.947, 0.024)], 14)

    for x in (-24.985, -21.535):
        for y in (120.266, 123.965):
            unit(terrace, "umbrella", "Garden   /   striped canopy", (x, y, 13.974), 0, umbrella)
    planting()


bell_mount()
cornices()
walk()
utility()
furnishing()

DISTRICT_VIEWS = [
    ("terrace", "West reading terrace", (-34.344, 120.901, 15.423), (-25.763, 123.243, 15.127), 22),
    ("headstock", "Inside the belfry", (0.749, 114.193, 25.338), (0.054, 119, 25.743), 25),
    ("roof-landing", "Roof stair pavilion", (30.173, 121.05, 15.639), (24.535, 125.057, 15.732), 25),
]
DISTRICT_REFS = {"roof-landing": "academy/outdoors/rooftop/rooftop-day.png"}
