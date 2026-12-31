"""Walking surfaces, stair doors and rooftop plant."""

from math import cos, pi, sin, tau

from craft import Mesh, bronze, bulb, glass, iron, ivory, lamp, navy, shade, sill
from school_roofs.fittings import (
    bend,
    brushed,
    east,
    felt,
    flagstones,
    gabion,
    lacquer,
    letters,
    patina,
    plant,
    rng,
    torus,
    turn_group,
    unit,
    weathered,
)


def door(g):
    """The stair pavilion has a metal fire door facing the service aisle."""
    g.box(iron, 0, -0.121, 1.278, 1.52, 0.258, 2.555)
    g.box(navy, 0, -0.253, 1.249, 1.362, 0.059, 2.379)
    g.box(lacquer, 0, -0.286, 1.249, 1.284, 0.018, 2.303)
    g.box(brushed, 0, -0.3, 0.281, 1.253, 0.021, 0.318)
    g.box(weathered, 0, -0.205, 0.077, 1.533, 0.389, 0.098)
    g.box(brushed, -0.183, -0.311, 1.599, 0.565, 0.042, 0.804)
    g.box(iron, -0.183, -0.34, 1.599, 0.495, 0.024, 0.746)
    g.box(glass, -0.183, -0.356, 1.599, 0.469, 0.028, 0.718)
    for i in range(5):
        g.box(weathered, -0.353 + 0.086 * i, -0.373, 1.604, 0.005, 0.006, 0.698)
    for i in range(8):
        g.box(weathered, -0.183, -0.373, 1.304 + 0.086 * i, 0.455, 0.006, 0.004)
    for t in (-1, 1):
        g.box(brushed, t * 0.713, -0.198, 1.264, 0.058, 0.226, 2.514)
        for z in (0.246, 1.294, 2.302):
            g.rod(iron, (t * 0.715, -0.287, z), (t * 0.715, -0.316, z), 0.012, 8)
    for z in (0.367, 1.224, 2.125):
        g.turn(brushed, -0.631, -0.318, [(z - 0.078, 0.019), (z + 0.078, 0.019)], 12)
        g.box(weathered, -0.631, -0.297, z, 0.127, 0.024, 0.122)
    g.box(brushed, 0.498, -0.315, 1.121, 0.13, 0.032, 0.318)
    g.rod(iron, (0.497, -0.333, 1.06), (0.497, -0.35, 1.06), 0.021, 12)
    bend(
        g,
        brushed,
        [(0.494, -0.327, 1.191), (0.494, -0.414, 1.191), (0.261, -0.414, 1.191), (0.261, -0.377, 1.191)],
        0.017,
    )
    g.box(brushed, -0.348, -0.33, 2.321, 0.356, 0.083, 0.067)
    bend(g, weathered, [(-0.424, -0.329, 2.378), (-0.149, -0.511, 2.384), (0.149, -0.323, 2.465)], 0.012)
    g.box(navy, 0, -0.158, 2.786, 1.516, 0.207, 0.268)
    g.box(brushed, 0, -0.368, 3.037, 2.029, 0.842, 0.066)
    # Two side stays, headed through-bolts and four kick plate screws.
    for s in (-1, 1):
        g.box(iron, s * 0.896, -0.023, 2.588, 0.106, 0.056, 0.199)
        for h in (2.526, 2.648):
            g.rod(brushed, (s * 0.896, -0.051, h), (s * 0.896, -0.064, h), 0.016, 6)
        for h in (0.158, 0.405):
            g.rod(iron, (s * 0.58, -0.309, h), (s * 0.58, -0.314, h), 0.009, 6)
        g.box(weathered, s * 0.572, -0.782, 3.027, 0.042, 0.063, 0.113)
    g.box(gabion, 0, -0.771, 3.027, 2.051, 0.054, 0.103)
    g.box(bulb, 0, -0.589, 2.997, 1.379, 0.064, 0.019)
    for s in (-1, 1):
        g.rod(weathered, (s * 0.896, -0.021, 2.587), (s * 0.896, -0.692, 3.009), 0.025)


def walk():
    # Slightly uneven warm paving takes its colour and 1.5 m joints from
    # the supplied view. Leave a perimeter channel beneath the parapet.
    g = Mesh()
    for x in (-27.4, 27.4):
        g.box(felt, x, 125, 13.845, 17.578, 17.578, 0.018)
        for i in range(12):
            for j in range(12):
                X = x + (i - 5.5) * 1.424
                Y = 125 + (j - 5.5) * 1.424
                g.box(rng.choice(flagstones), X, Y, 13.872, 1.409, 1.409, 0.049)
        # A closed mitred sweep connects the four runs without crossing
        # their top or underside planes. The bevel follows the same corners.
        for h, w, m in ((13.928, 0.085, weathered), (14.109, 0.271, bronze)):
            g.add(
                m,
                [(x + i * (8.595 + dw), 125 + j * (8.595 + dw), h + dz)
                 for dw, dz in ((w / 2, -0.0165), (w / 2, 0.0165), (-w / 2, 0.0165), (-w / 2, -0.0165))
                 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
                [(k + i, k + (i + 1) % 4, (k + 4) % 16 + (i + 1) % 4, (k + 4) % 16 + i)
                 for k in (0, 4, 8, 12) for i in range(4)],
            )
    g.finish("Roof walks   /   weathered concrete paving", east, bevel=0.005)
    g = Mesh()
    # Existing masonry and access ladder are kept visible. The new door fits
    # between the anchor brackets and the back edge of the pavilion.
    x, y = 22.777, 125.04
    for z, w, d, h, m in [
        (13.916, 5.437, 5.206, 0.043, felt),
        (13.956, 5.187, 5.002, 0.046, weathered),
        (14.021, 4.953, 4.789, 0.083, shade),
    ]:
        g.box(m, x, y, z, w, d, h)
    for side in (-1, 1):
        X = x + side * 2.126
        g.box(ivory, X, y - 2.114, 15.53, 0.184, 0.148, 2.751)
        g.box(ivory, X, y + 2.092, 15.53, 0.184, 0.148, 2.751)
        g.box(iron, X, y - 2.192, 15.532, 0.028, 0.019, 2.702)
    for dy in (-1.53, -0.891):
        X = x + 2.568
        # Seat each flange 3 mm below the zinc underside in the roofing felt.
        g.turn(brushed, X, y + dy, [(13.930, 0.118), (13.988, 0.118), (14.025, 0.053)], 16)
        for h in (0.43, 1.29, 2.23, 2.88):
            g.rod(weathered, (x + 2.192, y + dy, 13.84 + h), (x + 2.223, y + dy, 13.84 + h), 0.079, 12)
            for i in (-1, 1):
                g.rod(
                    iron,
                    (x + 2.201, y + dy + 0.051 * i, 13.84 + h),
                    (x + 2.231, y + dy + 0.051 * i, 13.84 + h),
                    0.011,
                    6,
                )
    for i in range(12):
        z = 14.085 + i * 0.294
        for j in range(12):
            Y = y - 1.44 + j * 0.04
            g.rod(gabion, (x + 2.568, Y, z), (x + 2.568, Y + 0.011, z), 0.029, 8)
    g.box(sill, x - 0.841, y + 0.138, 17.341, 1.587, 1.061, 0.274)
    g.box(weathered, x - 0.841, y + 0.138, 17.509, 1.694, 1.174, 0.063)
    for j in range(9):
        g.box(iron, x - 1.502 + 0.161 * j, y - 0.41, 17.341, 0.103, 0.039, 0.167)
    # Central window lamp with cylindrical opal diffuser and guard hoops.
    X = x + 1.837
    Y = y - 2.331
    g.turn(bulb, X, Y, [(16.301, 0.126), (16.347, 0.152), (16.596, 0.152), (16.645, 0.123)], 24)
    for h in (16.273, 16.353, 16.537, 16.63):
        g.turn(weathered, X, Y, [(h, 0.16), (h + 0.027, 0.16)], 24)
    for i in range(10):
        t = i * tau / 10
        x0, y0 = X + 0.157 * cos(t), Y + 0.157 * sin(t)
        g.rod(brushed, (x0, y0, 16.284), (x0, y0, 16.644), 0.0065)
    g.finish("Roof stairwell   /   ladder feet, flashing and porcelain lamp", east)
    unit(east, "door", "East stairwell   /   glazed service door", (24.968, 125.607, 13.933), pi / 2, door, 0.004)
    letters(east, "ROOF   01", (25.235, 125.607, 16.714), 0.153, ivory, pi / 2)
    lamp("Roof   /   side door", east, (25.532, 125.607, 16.693), 0, 38, (1, 0.83, 0.615), 0.38)

    def vent(g):
        # Flash around the existing round roof cowls. Four pads tied to the
        # curb support the raised hood above the return louvers.
        g.box(weathered, 0, 0, 0.118, 1.362, 1.362, 0.108)
        for s in (-1, 1):
            for t in (-1, 1):
                g.turn(brushed, s * 0.631, t * 0.631, [(0.169, 0.026), (0.173, 0.026)], 12)
                g.turn(iron, s * 0.631, t * 0.631, [(0.173, 0.017), (0.186, 0.017)], 6)
        g.box(felt, 0, 0, 0.168, 1.222, 1.222, 0.038)
        g.box(shade, 0, 0, 0.391, 1.107, 1.107, 0.419)
        for s in (-1, 1):
            for u in (-1, 1):
                g.box(brushed, s * 0.496, u * 0.496, 0.833, 0.085, 0.085, 0.556)
        # One dark continuous screen backs all three weather blades. Sweep the
        # zinc over mitred corners, returning the hem inside the screen.
        g.box(iron, 0, 0, 0.839, 1.003, 1.003, 0.488)
        for j in range(3):
            z = 0.684 + j * 0.111
            profile = [(0.499, 0.036), (0.5345, 0.007), (0.5345, -0.009), (0.499, 0.021)]
            g.add(
                weathered,
                [(s * r, t * r, z + h) for r, h in profile
                 for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
                [(k + i, k + i + 4, k + (i + 1) % 4 + 4, k + (i + 1) % 4)
                 for k in (0, 4, 8) for i in range(4)],
            )
        for s in (-1, 1):
            for t in (-1, 1):
                for z in (0.628, 1.007):
                    g.rod(iron, (s * 0.496, t * 0.536, z), (s * 0.496, t * 0.55, z), 0.014, 6)
        g.turn(brushed, 0, 0, [(1.377, 0.069), (1.398, 0.069), (1.419, 0.044)], 12, flat_caps=True)
        g.box(brushed, 0, 0, 1.093, 1.238, 1.238, 0.072)
        g.frustum(weathered, 0, 0, 1.116, 1.387, 1.234, 1.234, 0.091, 0.091)
        for s in (-1, 1):
            for t in (-1, 1):
                g.rod(brushed, (s * 0.61, t * 0.61, 1.12), (s * 0.044, t * 0.044, 1.391), 0.012)

    for X in (30.11, 34.93):
        unit(east, "vent", "Roof walk   /   capped vent", (X, 121.581, 13.84), 0, vent)

    # Protective edging, seals and corner irons on all existing louvred cowls.
    def louvres(g):
        g.box(felt, 0, 0, 0.073, 2.252, 2.275, 0.035)
        g.box(weathered, 0, 0, 0.119, 2.184, 2.213, 0.059)
        for t in (-1, 1):
            for s in (-1, 1):
                g.box(brushed, s * 0.978, t * 1.006, 0.657, 0.086, 0.086, 0.546)
                g.rod(weathered, (s * 1.087, t * 1.118, 0.883), (s * 0.842, t * 0.873, 1.155), 0.017)
        g.box(weathered, 0, 0, 1.169, 1.694, 1.741, 0.043)

    for x in (-27.4, 27.4):
        for k in (-5.22, -2.82, 2.82, 5.22):
            unit(plant, "cowls", "Equipment   /   louvre corner detailing", (x + k, 128.78, 13.82), 0, louvres)


def utility():
    def condenser(g):
        g.box(felt, 0, 0, 0.031, 1.376, 1.034, 0.059)
        for t in (-1, 1):
            g.box(iron, t * 0.518, 0, 0.121, 0.096, 0.912, 0.126)
        g.box(brushed, 0, 0, 0.64, 1.261, 0.831, 0.927)
        g.box(gabion, 0, -0.421, 0.643, 1.079, 0.047, 0.778)
        for i in range(19):
            g.box(weathered, -0.519 + i * 0.058, -0.45, 0.642, 0.021, 0.021, 0.785)
        for i in range(4):
            g.box(brushed, 0, -0.465, 0.378 + 0.176 * i, 1.082, 0.019, 0.014)
        g.box(gabion, 0, 0, 1.115, 1.176, 0.782, 0.046)
        g.turn(iron, 0, 0, [(1.125, 0.088), (1.182, 0.072)], 16)
        for j in range(5):
            t = j * tau / 5
            start = len(g.v)
            g.ell(weathered, 0, 0.208, 0, 0.098, 0.148, 0.014, 10)
            turn_group(g, start, (0, 0, 1.144), (0.071, 0.182, t))
        for i in range(4):
            torus(g, brushed, 0, 0, 1.186, 0.075 + i * 0.087, 0.008, 20)
            g.box(brushed, 0, 0, 1.192, 0.737, 0.013, 0.017, i * pi / 4)
        for side in (-1, 1):
            g.box(ivory, side * 0.63, 0, 0.638, 0.054, 0.762, 0.862)
            g.box(navy, side * 0.655, -0.162, 0.914, 0.014, 0.268, 0.093)
            for j in range(2):
                bend(
                    g,
                    patina,
                    [
                        (side * 0.637, 0.11 + 0.12 * j, 0.364),
                        (side * 0.733, 0.11 + 0.12 * j, 0.34),
                        (side * 0.745, 0.13 + 0.12 * j, 0.115),
                        (side * 0.745, 0.917, 0.114),
                    ],
                    0.021,
                )

    def tank(g):
        for s in (-1, 1):
            g.box(sill, s * 0.793, 0, 0.148, 0.416, 2.348, 0.288)
            g.box(iron, s * 0.793, 0, 0.352, 0.196, 2.276, 0.161)
            g.box(iron, 0, s * 0.861, 0.497, 2.39, 0.157, 0.171)
        g.turn(
            brushed,
            0,
            0,
            [
                (0.559, 1.179),
                (0.621, 1.228),
                (0.746, 1.246),
                (2.623, 1.246),
                (2.743, 1.208),
                (2.789, 1.099),
                (2.874, 0.467),
            ],
            48,
        )
        for j in range(5):
            torus(g, weathered, 0, 0, 0.744 + 0.463 * j, 1.245, 0.029, 40)
        g.turn(gabion, 0, 0, [(2.847, 0.449), (2.972, 0.428)], 32)
        g.turn(brushed, 0, 0, [(2.972, 0.465), (3.031, 0.467)], 36)
        for i in range(12):
            t = i * tau / 12
            x, y = 0.39 * cos(t), 0.39 * sin(t)
            g.turn(iron, x, y, [(3.022, 0.027), (3.063, 0.027)], 6, smooth=False)
        for t in (-1, 1):
            x = t * 0.269
            bend(
                g,
                weathered,
                [
                    (x, 1.201, 0.708),
                    (x, 1.477, 0.741),
                    (x, 1.477, 3.134),
                    (x, 1.364, 3.227),
                    (x, 1.126, 3.229),
                    (x, 1.066, 3.11),
                    (x, 1.066, 2.706),
                ],
                0.032,
            )
        for i in range(10):
            z = 0.904 + 0.226 * i
            g.rod(brushed, (-0.261, 1.482, z), (0.261, 1.482, z), 0.019, 8)
        bend(
            g,
            patina,
            [
                (0, -1.222, 1.061),
                (0, -1.551, 1.061),
                (0, -1.647, 0.977),
                (0, -1.651, 0.317),
                (0, -1.782, 0.163),
                (0, -2.105, 0.16),
            ],
            0.061,
            12,
        )
        g.turn(iron, 0, -1.65, [(0.477, 0.091), (0.554, 0.108), (0.653, 0.11), (0.769, 0.091)], 12)
        g.rod(iron, (0, -1.65, 0.601), (0, -1.797, 0.601), 0.023)
        start = len(g.v)
        torus(g, bronze, 0, 0, 0, 0.138, 0.014, 20)
        for i in range(3):
            g.box(bronze, 0, 0, 0, 0.287, 0.016, 0.016, i * pi / 3)
        turn_group(g, start, (0, -1.813, 0.601), (pi / 2, 0, 0))
        g.box(navy, 0, -1.244, 1.835, 0.655, 0.019, 0.283)

    g = Mesh()
    for i, x in enumerate((-1.7, 1.7)):
        unit(plant, "tank", "Library   /   insulated header tank", (x, 148.318, 13.79), 0, tank)
        letters(plant, "T - 0" + str(i + 1), (x, 147.053, 15.62), 0.167)
        g.rod(patina, (x, 146.212, 13.949), (0, 146.212, 13.949), 0.061, 12)
        for y in (145.713, 150.259):
            g.box(sill, x, y, 13.834, 3.239, 0.136, 0.084)
    g.turn(iron, 0, 146.207, [(13.786, 0.138), (13.953, 0.108)], 12)
    for x, y, h, n in [
        (-12.34, 126.58, 14.541, 4),
        (12.34, 126.58, 14.541, 4),
        (0, 153.581, 13.792, 5),
        (27.433, 131.38, 13.896, 2),
    ]:
        for i in range(n):
            unit(
                plant,
                "hvac",
                "Condensers   /   impeller and return line",
                (x + (i - (n - 1) * 0.5) * 1.741, y, h),
                0,
                condenser,
            )
        g.rod(iron, (x - n * 0.871, y + 0.917, h + 0.112), (x + n * 0.871, y + 0.917, h + 0.112), 0.054, 12)
        for t in (-1, 1):
            g.box(sill, x + t * n * 0.871, y + 0.917, h + 0.091, 0.227, 0.184, 0.192)
    g.finish("Services   /   distribution pipes and concrete plinths", plant)
