"""Rehearsal hall, dance studio and conditioning bays."""

from math import cos, pi, sin, sqrt, tau

from sports.architecture import arch_panel, masonry, window
from sports.site import (
    Part,
    balustrade,
    black,
    concrete,
    cream,
    glass,
    lead,
    light,
    luminaire,
    mat,
    oak,
    rail,
    rock,
    roof,
    row,
    silver,
    steel,
    steps,
    stone,
    wood,
)

FLIGHTS = ((0.05, 4.328), (4.378, 4.14))


def _bars(p, a, b):
    """Use the same three enamel tubes as the adjoining gallery."""
    for fraction in (0.38, 0.68, 1.0):
        h = 1.08 * fraction
        p.rod((*a[:2], a[2] + h), (*b[:2], b[2] + h), 0.032 if fraction == 1 else 0.016, rail)


def _post(p, x, y, foot, pitch):
    # The shoe sits on the actual tread, the grip follows the pitch line.
    top = pitch + 1.08
    p.cube((x, y, (foot + top) / 2), (0.054, 0.054, top - foot), steel)
    p.cube((x, y, foot + 0.015), (0.105, 0.105, 0.03), silver)


def stair_guards(p):
    """The two switchbacks share this layout with the installed map upgrade."""
    inner, outer = 0.125, 1.581
    front, turn, back = -2.80, 1.02, 2.21
    for level, (floor, height) in enumerate(FLIGHTS):
        rise = height / 26
        mid = floor + height / 2
        balustrade(p, (-outer, back), (outer, back), 3, mid)
        for side in (-1, 1):
            end = floor if side < 0 else floor + height
            # The foyer floor at the mouth of each flight is a separate slab.
            slab = (0.049, 4.357, 8.514)[level + int(side > 0)]
            for x in (side * inner, side * outer):
                _bars(p, (x, front, slab), (x, turn, mid))
                _post(p, x, front, slab, slab)
                _post(p, x, turn, mid, mid)
                for i in (3, 6, 9):
                    y = -2.74 + (i + 0.5) * 0.284
                    foot = end + ((i + 1) if side < 0 else -i) * rise
                    _post(p, x, y, foot, slab + (mid - slab) * (y - front) / (turn - front))
            x = side * outer
            _bars(p, (x, turn, mid), (x, back, mid))
            if slab > 1:
                _bars(p, (x, front, slab), (side * 1.727, -2.693, slab - 0.001))
        # Return across the narrow well only. The walking turn is behind it.
        _bars(p, (-inner, turn, mid), (inner, turn, mid))
    _bars(p, (-inner, front, 4.357), (inner, front, 4.357))
    # No upward flight at the top storey. Guard the drop on the left.
    _bars(p, (-1.727, -2.693, 8.513), (-outer, front, 8.514))
    _bars(p, (-outer, front, 8.514), (inner, front, 8.514))
    for x in (-outer, -0.728):
        _post(p, x, front, 8.514, 8.514)


def west_hall(studio, deep_blue):
    rose = mat("Rehearsal • salmon", "bb7062", shade="df9984", scale=4, bump=0.0013)
    grey = mat("Rehearsal • acoustic panels", "615e65", 0.7)
    silvered = mat("Rehearsal • silvered mirror", "fafbfd", 0.017, 1.0)
    beech = masonry(
        "Rehearsal • polished beech",
        "ba7739",
        "d59e54",
        "9d6531",
        (2.12, 0.16),
        0.00126,
        0.408,
        0.121,
        0.00042,
        0.09,
    )
    origin = (-45, 172, 0)
    p = Part()
    p.cube((0, 0, 0.021), (48, 20, 0.056), beech)
    for side in (-1, 1):
        # Only the corner piers continue below the first cornice. The upper
        # 6 m grid crosses both the foyer doors and the 5.25 m ground-floor windows.
        for x in range(-24, 25, 6):
            base = 0 if abs(x) == 24 else 4.38
            top = 13.2345
            p.cube((x, side * 9.91, (base + top) / 2), (0.672, 0.665, top - base), cream)
        for h in (0.381, 4.38, 8.493, 12.22):
            if h < 1:
                for t in (-1, 1):
                    p.cube((t * 12.804, side * 9.906, h), (22.792, 0.675, 0.232), cream)
            else:
                p.cube((0, side * 9.906, h), (48.4, 0.675, 0.232), cream)
            p.cube((side * 23.91, 0, h), (0.685, 20.016, 0.232), cream)
        p.cube((0, side * 9.929, 12.728), (48.28, 0.355, 0.894), rose)
        p.cube((0, side * 9.915, 13.205), (48.723, 0.669, 0.127), stone)
        p.cube((side * 23.94, 0, 12.703), (0.4, 19.91, 0.868), rose)
        p.cube((side * 23.94, 0, 13.205), (0.635, 20.473, 0.127), stone)
        for j in [-5, 0, 5]:
            p.cube((side * 23.92, j, 6.616), (0.618, 0.49, 13.207), cream)
        p.cube((side * 13.5, 0, 4.224), (21, 20, 0.229), grey)
        p.cube((side * 13.5, 0, 4.356), (21, 20, 0.041), beech)
        p.cube((side * 13.5, 0, 8.361), (21, 20, 0.229), grey)
        p.cube((side * 13.5, 0, 8.495), (21, 20, 0.041), beech)
        # Front opening into the staircase foyer.
        for x in (-2.153, 2.153):
            p.cube((x, side * 9.896, 1.322), (1.531, 0.413, 2.655), rose)
            p.cube((x, side * 9.925, 1.332), (1.22, 0.506, 2.416), cream)
        p.cube((0, side * 9.894, 3.502), (5.91, 0.446, 1.711), rose)
        p.cube((0, side * 9.634, 2.825), (6.027, 0.679, 0.268), cream)
        p.cube((0, side * 10.596, 2.905), (6.372, 1.932, 0.221), roof)
        # Meet the cross paths at Y = 158.36 and 184 with a 1 cm overlap.
        outer = 13.65 if side < 0 else 12.01
        inner = 9.952
        p.cube((0, side * (inner + outer) / 2, 0.018), (6.55, outer - inner, 0.036), concrete)
        for x in (-1.376, 1.376):
            p.cube((x, side * 9.91, 1.344), (0.088, 0.601, 2.625), lead)
            p.cube((x, side * 9.238, 1.319), (0.077, 1.31, 2.471), glass)
            for z in (0.135, 1.186, 2.521):
                p.cube((x, side * 9.238, z), (0.108, 1.32, 0.091), lead)
            p.cube((x, side * 8.652, 1.319), (0.111, 0.061, 2.471), lead)
        for y, length in ((-6.66, 6.552), (6.13, 7.49)):
            for z in (4.238, 8.394):
                p.cube((1.4975 * side, y, z), (2.995, length, 0.24), beech)
    for side in (-1, 1):
        p.cube((side * 22.881, 0, 12.428), (2.304, 20, 0.278), stone)
        p.cube((0, side * 8.922, 12.428), (43.47, 2.037, 0.278), stone)
        for k in range(2):
            z = 4.356 + k * 4.157
            p.cube((side * 2.37, -0.41, z - 0.129), (1.3, 5.963, 0.252), beech)
            balustrade(p, (side * 1.727, -2.693), (side * 1.727, 2.318), 4, z)
            # Butt the landing against the gallery at -3.384. Overrunning
            # this joint forced both floor halves away from the centreline.
            start, end = -3.384, -2.7175
            p.cube((side * 1.5, (start + end) / 2, z - 0.116), (3.0, end - start, 0.234), beech)

    p.finish(studio, "Barrel hall • salmon façade, cornices & floor plates", origin)

    p = Part()
    for floor, height in FLIGHTS:
        rise = height / 26
        mid = floor + height / 2
        steps(p, (-0.848, -2.74), 1.577, 0.284, rise, 13, floor)
        p.cube((0, 1.612, mid - 0.0925), (3.312, 1.333, 0.185), rock)
        steps(p, (0.848, 0.955), 1.577, -0.284, rise, 13, mid)
    stair_guards(p)
    for z in (0.05, 4.378, 8.518):
        for x in (-3, 3):
            for y, d in ((-8.5, 3.0), (1, 12.0), (9.5, 1.0)):
                p.cube((x, y, z + 1.95), (0.237, d, 3.91), cream)
            for y in (-6, 8):
                p.cube((x, y, z + 3.138), (0.248, 2.122, 1.531), cream)
                for s in (-1, 1):
                    p.cube((x, y + s * 0.943, z + 1.181), (0.313, 0.091, 2.368), wood)
                p.cube((x, y, z + 2.368), (0.315, 1.983, 0.083), wood)
    p.finish(studio, "Rehearsal • stairs, room entrances & access galleries", origin)

    # The upper galleries have a shallow arch on the track and campus sides.
    p = Part()
    window(
        p,
        6.0,
        8.384 - 4.396,  # Stack jambs at the actual storey pitch.
        0.61,
        2.279,
        2.914,
        margin=0.646,
        base=0,
        depth=0.33,
        wall=rose,
        trim=cream,
        frame=steel,
        columns=6,
        rows=1,
    )
    arch_panel(
        p,
        0,
        0.467,
        -2.51,
        2.51,
        lambda x: 2.72 + 0.668 * sqrt(max(0, 1 - (x / 2.51) ** 2)),
        lambda x: 2.92 + 0.668 * sqrt(max(0, 1 - (x / 2.51) ** 2)),
        cream,
    )
    row(
        p,
        studio,
        "Rehearsal • shallow fanlights",
        [((-66 + j * 6, 172 + side * 9.894, z), 0) for z in (4.396, 8.384) for side in (-1, 1) for j in range(8)],
    )
    p = Part()
    window(
        p,
        5.25,
        4.362,
        0.809,
        2.506,
        3.088,
        margin=0.629,
        depth=0.34,
        wall=rose,
        trim=cream,
        frame=steel,
        columns=6,
        rows=1,
    )
    row(
        p,
        studio,
        "Rehearsal • ground floor fanlights",
        [
            ((-45 + side * (5.625 + 5.25 * j), 172 + 9.897 * s, 0), 0)
            for side in (-1, 1)
            for s in (-1, 1)
            for j in range(4)
        ],
    )
    p = Part()
    p.cube((0, 0, 0.221), (5, 0.477, 0.437), cream)
    p.cube((0, 0, 3.431), (5, 0.469, 1.35), cream)
    p.cube((0, 0, 1.608), (4.413, 0.051, 2.437), glass)
    for x in (-2.305, 2.305):
        p.cube((x, 0, 1.613), (0.423, 0.438, 2.582), cream)
    for x in (-1.33, 1.33):
        p.cube((x, 0, 1.645), (0.046, 0.088, 2.47), steel)
    p.cube((0, 0, 0.756), (4.361, 0.1, 0.039), steel)
    row(
        p,
        studio,
        "Rehearsal • picture windows",
        [
            ((-45 + side * 23.906, 172 + j * 5 - 7.5, z), pi / 2)
            for side in (-1, 1)
            for j in range(4)
            for z in (0.035, 4.14, 8.237)
        ],
    )

    p = Part()

    def vault(y):
        return 12.516 + 1.65 * sqrt(max(0, 1 - (y / 7.96) ** 2))

    arch_panel(p, 0, 43.489, -7.964, 7.964, vault, lambda x: vault(x) + 0.07, glass, 56)
    for j in range(25):
        x = 1.81 * j - 21.72
        arch_panel(
            p,
            x,
            0.076 if j % 3 else 0.192,
            -7.97,
            7.97,
            lambda y: vault(y) - 0.048,
            lambda y: vault(y) + 0.13,
            silver,
            56,
        )
    for j in range(16):
        y = 7.897 * sin(pi * (j / 15 - 0.5))
        p.cube((y, 0, vault(y) + 0.025), (0.067, 43.62, 0.098), steel)
    for x in (-21.72, 21.72):
        arch_panel(p, x, 0.218, -7.952, 7.952, lambda y: 12.366, vault, cream, 36)
    p.finish(studio, "Rehearsal • barrel roof lantern", origin, pi / 2)

    p = Part()
    p.cube((13.57, 0.0, 4.063), (20.781, 19.836, 0.179), grey)
    p.cube((13.594, 6.424, 2.16), (20.79, 0.27, 4.25), cream)
    for i in range(18):
        x = 3.707 + 1.111 * i
        p.cube((x, 6.272, 1.414), (1.1, 0.071, 2.099), silvered)
        p.cube((x + 0.553, 6.238, 1.414), (0.012, 0.015, 2.111), steel)
    p.cube((13.467, 6.185, 0.314), (20.532, 0.225, 0.082), wood)
    p.cube((13.467, 6.236, 2.755), (20.532, 0.14, 0.066), wood)
    p.cube((13.453, 6.334, 0.146), (20.57, 0.349, 0.192), oak)
    p.cube((13.461, -8.603, 2.033), (20.648, 0.152, 4.08), cream)
    for z in (0.936, 1.261):
        p.rod((3.864, -8.314, z), (23.306, -8.314, z), 0.033, oak)
        for i in range(10):
            x = 4.014 + i * 2.087
            p.rod((x, -8.326, z), (x, -8.543, z - 0.08), 0.015, steel)
    for x in (4, 8, 18.5, 22.5):
        p.cube((x, 6.136, 3.263), (0.475, 0.299, 0.283), lead, (0.282, 0, 0))
        for dx in (-0.121, 0.121):
            p.rod((x + dx, 6.031, 3.24), (x + dx, 5.951, 3.21), 0.082, black, 12)
    p.rod((13.5, 6.126, 3.204), (13.5, 6.287, 3.204), 0.215, silver, 32)
    p.rod((13.5, 6.103, 3.204), (13.5, 6.127, 3.204), 0.19, rail, 32)
    for i in range(12):
        a = i * tau / 12
        p.cube((13.5 + 0.163 * sin(a), 6.092, 3.204 + 0.163 * cos(a)), (0.011, 0.015, 0.037), lead, (0, a, 0))
    p.rod((13.5, 6.08, 3.204), (13.438, 6.08, 3.274), 0.009, black)
    p.rod((13.5, 6.08, 3.204), (13.598, 6.08, 3.307), 0.007, black)
    for i in range(6):
        y = 4.799 - i * 2.367
        p.cube((13.48, y, 3.864), (20.67, 0.077, 0.081), lead)
        for j in range(10):
            x = 4.402 + 2.009 * j
            p.pole(x, y, 3.681, 3.843, 0.029, silver, 8)
            p.pole(x, y, 3.512, 3.743, 0.112, lead, 16)
            p.pole(x, y, 3.499, 3.517, 0.101, light, 16)
    for x in (7.476, 15.523, 19.586):
        p.cube((x, -1.11, 3.806), (0.282, 14.743, 0.297), stone)
        for y in (-3.52, 1.164):
            p.cube((x - 1, y, 3.905), (1.25, 1.117, 0.084), rock)
            p.cube((x - 1, y, 3.851), (1.041, 0.91, 0.063), lead)
            for j in range(16):
                p.cube((x - 1, y - 0.39 + j * 0.052, 3.814), (0.901, 0.017, 0.024), silver)
    p.finish(studio, "Dance studio • silvered wall, barre & track lights", origin, bev=0.002)
    for x in [-38, -31.5, -25.3]:
        for y in (166.99, 173.83):
            luminaire(studio, "Rehearsal wash", (x, y, 3.46), 235, 4)

    # The practice wing is fitted out with stretching mats and barre rails.
    p = Part()
    mat_blue = mat("Stretch mats", "5780b0", 0.85)
    for z in (0.05, 4.378, 8.518):
        for side in (-1, 1):
            for h in (0.87, 1.174):
                p.rod((-23.26, 9.184 * side, z + h), (-3.71, 9.184 * side, z + h), 0.035, oak)
            for j in range(10):
                x = -22.5 + 1.999 * j
                p.pole(x, side * 9.184, z, z + 1.182, 0.037, steel)
                p.pole(x, side * 9.184, z, z + 0.08, 0.107, steel)
        for j in range(7):
            x = -21.34 + j * 2.649
            for i in range(4):
                y = -5.972 + i * 3.994
                p.cube((x, y, z + 0.024), (0.932, 2.168, 0.04), mat_blue)
                p.rod(
                    (x - 0.455, y - 0.959, z + 0.138),
                    (x + 0.455, y - 0.959, z + 0.138),
                    0.094,
                    deep_blue,
                    12,
                )
            p.cube((x, 0, z + 3.676), (0.138, 19.5, 0.226), oak)
            for y in (-6, -2, 2, 6):
                p.cube((x, y, z + 3.57), (0.214, 1.556, 0.085), light)
    p.finish(studio, "West conditioning bays • stretch mats & warm-up rails", origin)
