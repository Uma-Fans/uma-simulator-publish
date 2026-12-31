"""Tennis courts, training facilities and connecting plazas."""

import math
from math import pi, tau

from joinery import arc_rect
from sports.architecture import masonry
from sports.gymnasium import floor_ring
from sports.site import (
    Part,
    black,
    brass,
    brick,
    concrete,
    cream,
    fitness,
    glass,
    iron,
    lead,
    light,
    luminaire,
    mat,
    oak,
    rail,
    red,
    roof,
    row,
    signage,
    silver,
    steel,
    stone,
    tennis,
    wood,
)


def eased(p, material, center, size, radius, edge):
    """Flat caps, two corner cuts and a narrow rolled edge, including the feet."""
    x, y, z = center
    w, d, h = size
    p.profile(
        [
            [(x + dx, y + dy, z + height) for dx, dy in arc_rect(w - 2 * t, d - 2 * t, radius - t, 2)]
            for height, t in ((-h / 2, edge), (-h / 2 + edge, 0), (h / 2 - edge, 0), (h / 2, edge))
        ],
        material,
    )


def tennis_club():
    surround = mat("Acrylic • clay border", "a85346", 0.83, shade="b56150", scale=1, bump=0.001)
    playing = mat("Acrylic • malachite green", "409670", 0.87, shade="4aa47d", scale=1, bump=0.001)
    p = Part()
    p.cube((0, 0, 0.023), (34, 17, 0.046), surround)
    p.cube((0, 0, 0.047), (23.77, 10.97, 0.004), playing)
    for dy in (-5.485, -4.115, 4.115, 5.485):
        p.cube((0, dy, 0.051), (23.77, 0.057, 0.003), rail)
    for s in (-1, 1):
        p.cube((11.885 * s, 0, 0.051), (0.097, 10.99, 0.004), rail)
        p.cube((6.40 * s, 0, 0.051), (0.059, 8.25, 0.003), rail)
        p.cube((11.805 * s, 0, 0.051), (0.124, 0.05, 0.003), rail)
        p.pole(0, s * 6.395, 0.119, 1.117, 0.056, iron, 12)
        p.pole(0, s * 6.395, 1.117, 1.16, 0.063, brass, 12)
        p.pole(0, s * 6.395, 1.16, 1.176, 0.063, brass, 12, 0.048)
        eased(p, iron, (0, s * 6.395, 0.058), (0.306, 0.204, 0.024), 0.037, 0.004)
        p.pole(0, s * 6.395, 0.07, 0.091, 0.092, steel, 12, 0.073)
        p.pole(0, s * 6.395, 0.091, 0.119, 0.066, brass, 12, 0.058)
        for x in (-0.122, 0.122):
            p.pole(x, s * 6.395, 0.07, 0.075, 0.021, silver)
            p.pole(x, s * 6.395, 0.075, 0.086, 0.014, steel, 6)
    # The two slopes of the tape meet at a single section over the centre strap.
    tape = []
    for y in (-6.395, 0, 6.395):
        z = 1.039 + (abs(y) - 3.194) * math.tan(0.0217)
        tape.append([(0.021 * i, y, z + 0.0295 * j) for i, j in ((-1, -1), (-1, 1), (1, 1), (1, -1))])
    p.profile(tape, rail)
    p.cube((0, 0, 0.513), (0.04, 0.047, 0.917), rail)
    for i in range(239):
        y = -6.36 + i * 12.72 / 238
        z = 1.021 + abs(y) * 0.0217
        p.cube((0, y, z * 0.5), (0.005, 0.006, z - 0.115), black)
    # The knotted rows follow the sag of the bound tape at the top.
    for i in range(20):
        t = i / 19
        for s in (-1, 1):
            p.cube(
                (0, s * 3.194, 0.062 + t * (1.039 - 0.062)),
                (0.006, 6.393, 0.005),
                black,
                (s * math.atan(t * 0.0217), 0, 0),
            )
    for s in (-1, 1):
        for j in range(8):
            y = j * 2.42 - 8.47
            p.pole(s * 16.94, y, 0, 3.62, 0.036, iron)
        for z in (0.165, 1.823, 3.56):
            p.rod((s * 16.94, -8.47, z), (s * 16.94, 8.47, z), 0.033, iron)
        for i in range(141):
            p.cube((s * 16.94, -8.46 + i * 0.12, 1.84), (0.006, 0.006, 3.384), iron)
        for i in range(29):
            p.cube((s * 16.94, 0, 0.187 + i * 0.12), (0.006, 16.94, 0.006), iron)
        eased(p, oak, (s * 3.172, 7.842, 0.473), (3.205, 0.441, 0.094), 0.037, 0.008)
        for x in (-1.261, 1.261):
            p.cube((s * 3.172 + x, 7.842, 0.241), (0.111, 0.396, 0.386), silver)
            eased(p, steel, (s * 3.172 + x, 7.842, 0.057), (0.135, 0.416, 0.022), 0.018, 0.004)
            for y in (7.693, 7.991):
                p.pole(s * 3.172 + x, y, 0.517, 0.522, 0.009, steel, 8)
        for x in (3, 6, 9, 12, 15):
            p.pole(s * x, -8.47, 0, 2.532, 0.036, iron)
    for z in (0.217, 1.433, 2.503):
        p.rod((-17, -8.47, z), (17, -8.47, z), 0.035, iron)
    for i in range(171):
        p.cube((i * 0.2 - 17, -8.47, 1.34), (0.006, 0.006, 2.36), iron)
    for i in range(13):
        p.cube((0, -8.47, 0.217 + i * 0.185), (34, 0.006, 0.006), iron)
    for s in (-1, 1):
        for y in (7.811, 6.891):
            p.pole(s * 0.495, y, 0.046, 0.081, 0.055, steel, 10, 0.046)
        p.rod((s * 0.495, 7.811, 0.058), (s * 0.343, 7.366, 2.17), 0.032, rail)
        p.rod((s * 0.495, 6.891, 0.058), (s * 0.343, 7.038, 2.17), 0.032, rail)
    for k in range(5):
        p.cube((0, 7.759 - k * 0.072, 0.326 + k * 0.362), (0.92 - k * 0.053, 0.147, 0.062), steel)
    p.pole(0, -8.47, 0, 2.532, 0.036, iron)
    eased(p, oak, (0, 7.251, 2.012), (0.91, 0.712, 0.091), 0.047, 0.008)
    eased(p, oak, (0, 7.581, 2.269), (0.91, 0.09, 0.485), 0.026, 0.009)
    row(
        p,
        tennis,
        "Tennis • regulation doubles, umpire seat and fencing",
        [((x, 16.6, 0), 0) for x in (102.4, 137.22)],
    )
    p = Part()
    p.cube((0, 0, 0.793), (0.42, 0.29, 1.556), lead)
    eased(p, cream, (0, 0, 1.759), (0.704, 0.39, 0.552), 0.048, 0.014)
    row(p, tennis, "Court identification", [((x, 25, 0), 0) for x in (86, 154)])
    for i, x in enumerate((86, 154)):
        signage(tennis, "Court", f"{i + 1:02}", (x, 25.22, 1.756), 0.39, pi, iron)


def training_room():
    pos = (167.5, 46.5, 0)
    blue = mat("Weight plates • cobalt", "1451b9", 0.29, 0.256)
    rubber = masonry("Training floor • EVA", "605968", "847c88", "53525e", (1.0, 1.0), 0.004, 0, 0.72, 0.001, 0.02)
    p = Part()
    p.cube((0, 0, 0.026), (14, 35, 0.052), rubber)
    p.cube((0, 0, 4.03), (14.2, 35, 0.27), cream)
    p.cube((0, 0, 4.36), (14.72, 35.64, 0.41), roof)
    p.cube((0, 0, 4.561), (13.61, 34.66, 0.046), stone)
    for side in (-1, 1):
        p.cube((side * 7, 0, 0.52), (0.323, 35, 1.04), brick)
        p.cube((side * 7, 0, 1.07), (0.478, 35, 0.137), cream)
        p.cube((side * 7, 0, 3.52), (0.323, 35, 0.93), brick)
        p.cube((side * 7, 0, 3.954), (0.571, 35.466, 0.335), cream)
        p.cube((side * 7, 0, 4.771), (0.351, 35.66, 0.449), cream)
        p.cube((0, side * 17.49, 4.771), (14.534, 0.356, 0.449), cream)
        p.cube((side * 7.005, 0, 2.102), (0.033, 35, 2.088), glass)
        for j in range(11):
            y = -17.5 + 3.5 * j
            p.cube((side * 7, y, 2.089), (0.424, 0.355, 4.18), cream)
            if j < 10:
                p.cube((side * 7, y + 1.75, 2.042), (0.088, 0.052, 2.08), lead)
                p.cube((side * 7, y + 1.75, 3.066), (0.11, 3.51, 0.076), lead)
        p.cube((side * 3.76, 0, 3.757), (0.27, 35, 0.322), cream)
        p.cube((0, side * 17.5, 3.29), (14.22, 0.33, 1.557), brick)
        # The open doors are flanked by deep reveals with fanlights.
        p.cube((side * 4.064, -17.5, 0.309), (5.889, 0.35, 0.618), brick)
        p.cube((side * 4.064, -17.5, 2.477), (5.889, 0.35, 0.122), brick)
        p.cube((side * 4.1, -17.5, 1.519), (0.194, 0.35, 1.815), brick)
        p.cube((side * 1.17, -17.5, 1.31), (0.175, 0.38, 2.61), rail)
        for center in (2.623, 5.495):
            x = side * center
            p.cube((x, -17.532, 1.516), (2.677, 0.021, 1.797), glass)
            for dx in (-1.35, 0, 1.35):
                p.cube((x + dx, -17.532, 1.514), (0.078 if dx else 0.043, 0.123, 1.816), lead)
            for h in (0.63, 2.033, 2.4):
                p.cube((x, -17.532, h), (2.713, 0.102, 0.056), lead)
            p.cube((x, -17.508, 0.593), (2.819, 0.464, 0.082), stone)
        p.cube((side * 3.58, 2.58, 4.959), (2.58, 4.49, 0.76), stone)
        for i in range(2):
            y = 1.5 + i * 2.178
            p.pole(side * 3.58, y, 5.329, 5.39, 0.87, lead, 24)
            for k in range(6):
                p.cube((side * 3.58, y, 5.405), (0.041, 1.763, 0.037), silver, (0, 0, k * pi / 6))
            for r in (0.211, 0.443, 0.665, 0.833):
                floor_ring(p, side * 3.58, y, 5.418, r, 0.028, 0, tau, silver, 28)
    p.cube((0, 17.5, 1.302), (14.084, 0.39, 2.613), cream)
    p.cube((0, -18.03, 2.853), (6.88, 1.675, 0.236), roof)
    for y in [-10.5, -3.5, 3.5, 10.5]:
        p.cube((0, y, 3.712), (14, 0.38, 0.401), cream)
        for x in [-3.76, 3.76]:
            p.cube((x, y, 1.952), (0.437, 0.445, 3.807), cream)
            p.cube((x, y, 0.163), (0.496, 0.496, 0.233), wood)
    for y in range(-14, 17, 4):
        for x in (-5.55, -1.93, 1.93, 5.55):
            p.cube((x, y, 3.849), (1.596, 0.456, 0.067), steel)
            p.cube((x, y, 3.812), (1.494, 0.379, 0.033), light)
    p.finish(fitness, "Fitness • clerestory, grid ceiling and ventilation", pos)
    for y in (33, 39, 45, 51, 57, 62):
        luminaire(fitness, "Gym bounce", (167.5, y, 3.592), 367, 4)
    # Treadmills along the windows.
    p = Part()
    p.cube((0, 0, 0.167), (0.797, 1.939, 0.182), black)
    p.cube((0, -0.106, 0.272), (0.549, 1.595, 0.046), lead)
    p.cube((0, 0.832, 0.342), (0.814, 0.299, 0.191), steel, (-0.19, 0, 0))
    for x in (-0.374, 0.374):
        p.cube((x, 0, 0.259), (0.126, 1.877, 0.101), steel)
        p.rod((x, 0.561, 0.259), (x, 0.773, 1.446), 0.048, silver)
        p.rod((x, 0.707, 1.188), (x, 0.134, 1.112), 0.035, black)
        p.rod((x, 0.766, 1.434), (x, 0.443, 1.315), 0.052, lead)
    p.cube((0, 0.641, 1.46), (0.826, 0.311, 0.16), lead, (0.443, 0, 0))
    p.cube((0, 0.606, 1.546), (0.371, 0.172, 0.022), glass, (0.443, 0, 0))
    for x in (-0.319, 0.319):
        p.pole(x, 0.572, 1.51, 1.546, 0.037, red, 12)
    row(p, fitness, "Cardio • treadmill", [((162.13, 32 + j * 1.44, 0), pi / 2) for j in range(15)], 0.011)
    # Bench press and alternating plates.
    p = Part()
    for x in (-0.581, 0.581):
        eased(p, lead, (x, 0.28, 0.103), (0.16, 1.117, 0.099), 0.024, 0.006)
        p.cube((x, 0.385, 0.827), (0.082, 0.083, 1.497), steel)
        for i in range(8):
            p.rod((x, 0.346, 0.661 + i * 0.099), (x, 0.335, 0.661 + i * 0.099), 0.014, black)
        p.cube((x, 0.319, 1.229), (0.092, 0.126, 0.064), lead)
    p.cube((0, 0.4, 0.28), (1.199, 0.086, 0.169), red)
    p.cube((0, 0.391, 0.374), (0.113, 0.158, 0.118), red)
    p.cube((0, -0.163, 0.374), (0.119, 1.28, 0.074), lead)
    eased(p, black, (0, -0.159, 0.46), (0.337, 1.592, 0.127), 0.043, 0.014)
    p.cube((0, -0.785, 0.245), (0.086, 0.19, 0.345), red)
    eased(p, lead, (0, -0.806, 0.118), (0.545, 0.113, 0.099), 0.028, 0.008)
    for x in (-0.219, 0.219):
        eased(p, black, (x, -0.806, 0.066), (0.117, 0.127, 0.028), 0.017, 0.004)
    p.rod((-1.077, 0.269, 1.288), (1.077, 0.269, 1.288), 0.023, silver, 12)
    for side in (-1, 1):
        for k, col in enumerate((black, blue, black)):
            r = 0.217 if k == 0 else 0.189 - k * 0.017
            # Rounded plate rims retain planar faces. Only the rim is
            # interpolated, with no modifier on the 16 small rack sockets.
            x = side * (0.7235 + 0.058 * k)
            first = len(p.f)
            rings = []
            for dx, inset in ((-0.0275, 0.01), (-0.018, 0), (0.018, 0), (0.0275, 0.01)):
                rings.append([
                    (x + dx, 0.269 + (r - inset) * math.cos(a), 1.288 + (r - inset) * math.sin(a))
                    for a in (tau * j / 24 for j in range(24))
                ])
            p.profile(rings, col)
            p.smooth.extend(range(first, len(p.f) - 2))
        p.rod((0.871 * side, 0.269, 1.288), (0.923 * side, 0.269, 1.288), 0.052, steel, 12)
    row(
        p,
        fitness,
        "Strength • plate-loaded press",
        [((x, y, 0), 0) for x in (165.785, 169.18) for y in (35, 38.51, 41.9, 45.52)],
    )
    p = Part()
    # Fit both legs under the shelf ends. The largest plates reach X=1.285.
    for x in (-1.326, 1.326):
        for s in (-1, 1):
            eased(p, lead, (x, s * 0.49, 0.069), (0.108, 0.143, 0.034), 0.026, 0.006)
            p.beam((x, s * 0.49, 0.07), (x, s * 0.111, 0.931), 0.074, 0.087, lead)
    for s in (-1, 1):
        for i in range(2):
            z = 0.537 + i * 0.417
            y = s * (0.321 - 0.144 * i)
            # The shelf touches the underside of each weight without
            # changing any of the dumbbell axes.
            p.cube((0, y, z - 0.0305), (2.76, 0.201, 0.061), steel)
            for k in range(9):
                x = 0.29 * (k - 4)
                r = 0.085 + k * 0.005
                axis = z + r
                p.rod((x, y - 0.15, axis), (x, y + 0.15, axis), 0.021, silver, 8)
                for j in (-1, 1):
                    p.rod((x, y + 0.079 * j, axis), (x, y + 0.16 * j, axis), r, black, 8)
                    p.rod((x, y + 0.159 * j, axis), (x, y + 0.165 * j, axis), r * 0.72, blue, 8, r * 0.68)
    row(
        p,
        fitness,
        "Strength • dumbbell A-frame",
        [((173.025, y, 0), pi / 2) for y in (33, 37, 41, 45, 49, 53)],
    )
    p = Part()
    p.cube((0, 0, 0.997), (1.036, 0.676, 1.891), lead)
    for i in range(3):
        x = (i - 1) * 0.331
        p.cube((x, -0.348, 0.997), (0.324, 0.051, 1.845), steel)
        p.cube((x + 0.097, -0.389, 1.071), (0.04, 0.03, 0.24), silver)
        for j in range(5):
            # Folded ventilation lips cast a narrow shadow under each opening.
            z = 1.62 + j * 0.046
            p.profile([
                [(end, -0.372, z - 0.007), (end, -0.391, z - 0.007), (end, -0.372, z + 0.007)]
                for end in (x + 0.103, x - 0.103)
            ], lead)
    row(
        p,
        fitness,
        "Fitness • numbered locker bank",
        [((162.6 + 1.054 * j, 63.438, 0), 0) for j in range(11)],
        0.005,
    )
    for i in range(3):
        p = Part()
        p.cube((0, 0, 0.262), (0.132, 2.48, 0.404), wood)
        p.cube((0, 0, 0.492), (0.87, 3.183, 0.066), oak)
        for x in (-0.379, 0.379):
            p.cube((x, 0, 0.126), (0.111, 2.694, 0.146), wood)
            p.cube((x, 0, 0.299), (0.137, 0.22, 0.345), wood)
        p.finish(fitness, "Fitness • change bench", (165.3 + 2.92 * i, 59.08, 0), bev=0.015)


def plazas():
    p = Part()
    # Keep the west entrance open to the academy, continue south to warm-up.
    p.cube((0, 0, 0.017), (91, 4.81, 0.034), concrete)
    row(p, tennis, "Promenade • east crossing", [((130.5, y, 0), 0) for y in (27.782, 81.69)])
    p = Part()
    p.cube((127.453, 54.73, 0.016), (3.61, 49.1, 0.032), concrete)
    p.cube((87.64, 54.719, 0.017), (4.41, 49.05, 0.034), concrete)
    p.cube((87.61, 123, 0.017), (4.328, 78.122, 0.034), concrete)
    p.cube((130.5, 165.6, 0.017), (91, 4.84, 0.034), concrete)
    p.cube((168, 123, 0.017), (4.18, 79.15, 0.034), concrete)
    for y in (89, 151):
        p.cube((157.89, y, 0.017), (15.911, 3.48, 0.034), concrete)
    p.cube((114, 85, 0.013), (4.27, 2.24, 0.026), concrete)
    p.cube((114, 157.62, 0.012), (4.27, 11.35, 0.024), concrete)
    p.cube((158.675, 54.7, 0.016), (2.135, 49.079, 0.032), concrete)
    p.cube((167.31, 71.805, 0.016), (3.187, 14.811, 0.032), concrete)
    p.finish(tennis, "Promenade • sports circuit")
