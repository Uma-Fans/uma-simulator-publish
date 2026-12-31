"""Bathrooms, laundry rooms and the shared residential kitchens."""

from math import cos, pi, sin, tau

from craft import Mesh, iron, ivory, oak, sill, teak, trim
from lodgings.fittings import message_board, plant, puff
from lodgings.site import (
    ash,
    at_house,
    bluepaint,
    cedar,
    celery,
    citrus,
    corn,
    dark,
    ink,
    jade,
    join,
    linen,
    nightlight,
    petal,
    place_many,
    prints,
    rice,
    soft,
    steel,
    stories,
    terrazzo,
    tile,
    tomato,
    visor,
)


def sink(m, x, y, z, bounds, direction=1):
    """Join a recessed sink and a bent swan-neck spout to a cut-out worktop."""
    x0, x1, y0, y1 = bounds
    top = ivory if direction == 1 else trim
    for a, b, c, d in (
        (x0, x - 0.26, y0, y1),
        (x + 0.26, x1, y0, y1),
        (x - 0.26, x + 0.26, y0, y - 0.198),
        (x - 0.26, x + 0.26, y + 0.198, y1),
    ):
        m.slab(top, a, b, c, d, z - 0.061, z)
    # The rolled lip and sloping bowl are four joined, nested rectangular rings.
    vertices = []
    faces = []
    for h, w, d in (
        (-0.008, 0.291, 0.226),
        (0.008, 0.291, 0.226),
        (0.011, 0.258, 0.197),
        (0.003, 0.241, 0.181),
        (-0.117, 0.207, 0.155),
        (-0.124, 0.194, 0.142),
    ):
        base = len(vertices)
        vertices.extend((x + i * w, y + j * d, z + h) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1)))
        if base:
            for j in range(4):
                a, b = base + j, base + (j + 1) % 4
                faces.append((a - 4, b - 4, b, a))
    faces.append(tuple(range(base, base + 4)))
    m.add(steel if direction == 1 else rice, vertices, faces)
    m.turn(steel, x, y, [(z - 0.125, 0.043), (z - 0.12, 0.042)], 16)
    for i in range(7):
        a = i * tau / 7
        m.turn(ink, x + 0.025 * sin(a), y + 0.025 * cos(a), [(z - 0.122, 0.006), (z - 0.119, 0.006)], 6)
    for t in (-1, 1):
        u = x + 0.142 * t
        v = y + 0.257 * direction
        m.turn(steel, u, v, [(z, 0.031), (z + 0.053, 0.024), (z + 0.061, 0.031)], 12)
        m.rod(steel, (u, v, z + 0.054), (u + t * 0.056, v, z + 0.054), 0.012, 9)
        m.turn(petal if t < 0 else bluepaint, u, v, [(z + 0.06, 0.016), (z + 0.064, 0.014)], 10)
    v = y + 0.254 * direction
    m.turn(steel, x, v, [(z, 0.043), (z + 0.022, 0.036), (z + 0.03, 0.017), (z + 0.193, 0.016)], 12)
    for j in range(11):
        a, b = pi * j / 11, pi * (j + 1) / 11
        m.rod(
            steel,
            *[(x, y + direction * (0.154 + 0.1 * cos(t)), z + 0.192 + 0.1 * sin(t)) for t in (a, b)],
            0.016,
            10,
        )
    m.turn(steel, x, y + 0.054 * direction, [(z + 0.151, 0.02), (z + 0.186, 0.021), (z + 0.201, 0.016)], 10)
    # Pump dispenser on the dry side of each worktop.
    u = x + 0.396
    v = y + 0.19 * direction
    m.turn(jade, u, v, [(z, 0.048), (z + 0.016, 0.05), (z + 0.13, 0.05), (z + 0.146, 0.022)], 12)
    m.turn(trim, u, v, [(z + 0.145, 0.025), (z + 0.159, 0.025), (z + 0.165, 0.013), (z + 0.197, 0.013)], 10)
    m.box(steel, u - 0.025, v, z + 0.196, 0.087, 0.024, 0.011)


def utility_lighting(m):
    m.box(steel, 0, 1.837, 3.244, 1.343, 0.532, 0.096)
    m.box(nightlight, 0, 1.837, 3.19, 1.23, 0.475, 0.019)


def bathroom():
    m = Mesh()
    utility_lighting(m)
    # Frosted panels, shower fittings and a separate toilet cubicle.
    m.box(tile, 0, 3.771, 0.676, 4.074, 0.029, 1.341)
    for s in (-1, 1):
        # Both side linings return to the edge of the washroom window.
        m.box(tile, s * 1.993, 2.171, 0.864, 0.133, 3.198, 1.716)
        m.box(cedar, s * 1.977, 2.171, 0.053, 0.133, 3.224, 0.104)
        m.box(jade, s * 0.873, 2.924, 1.161, 0.073, 1.748, 2.006)
        m.box(steel, s * 0.873, 2.024, 1.165, 0.044, 0.044, 2.32)
        m.box(steel, s * 1.449, 2.024, 2.243, 1.195, 0.051, 0.094)
        m.box(soft, s * 1.823, 2.024, 1.205, 0.445, 0.069, 1.947)
        for t in (-1, 1):
            m.box(steel, s * 1.823 + t * 0.22, 2.018, 1.19, 0.051, 0.071, 2.117)
    m.box(terrazzo, 1.461, 2.925, 0.049, 1.116, 1.679, 0.095)
    m.turn(sill, 1.477, 3.018, [(0.098, 0.086), (0.106, 0.085)], 14)
    m.rod(steel, (1.453, 3.694, 0.984), (1.453, 3.694, 2.14), 0.016)
    m.rod(steel, (1.453, 3.694, 2.14), (1.453, 3.353, 2.14), 0.016)
    m.turn(steel, 1.453, 3.353, [(2.056, 0.104), (2.104, 0.089), (2.14, 0.056)], 14)
    m.rod(steel, (1.312, 3.659, 1.083), (1.596, 3.659, 1.083), 0.038)
    m.box(trim, -1.489, 3.532, 0.634, 0.421, 0.226, 0.563)
    m.box(steel, -1.489, 3.532, 0.922, 0.104, 0.084, 0.023)
    m.turn(
        trim, -1.489, 3.163, [(0.015, 0.187), (0.056, 0.19), (0.236, 0.112), (0.361, 0.192), (0.408, 0.208)], 16
    )
    puff(m, trim, -1.489, 3.124, 0.431, 0.409, 0.562, 0.091)
    m.box(cedar, 1.364, 0.455, 0.402, 1.231, 0.718, 0.757)
    m.box(cedar, 1.364, 0.775, 0.831, 1.231, 0.078, 0.156)
    for t in (-1, 1):
        u = 1.364 + 0.302 * t
        m.box(oak, u, 0.813, 0.477, 0.594, 0.026, 0.741)
        m.box(steel, u, 0.837, 0.768, 0.178, 0.033, 0.017)
        m.box(cedar, 1.364 + 0.563 * t, 0.438, 0.835, 0.104, 0.676, 0.148)
    sink(m, 1.364, 0.47, 0.9475, (0.7115, 2.0165, 0.0655, 0.8445), -1)
    m.box(cedar, 1.364, 0.079, 1.671, 0.974, 0.063, 0.816)
    m.box(steel, 1.364, 0.116, 1.671, 1.029, 0.047, 0.877)
    m.box(soft, 1.364, 0.152, 1.671, 0.974, 0.038, 0.829)
    m.box(nightlight, 1.364, 0.181, 2.171, 0.922, 0.049, 0.046)
    m.rod(steel, (-1.821, 0.806, 1.178), (-1.821, 1.801, 1.178), 0.016)
    # Braced towel rack, shower riser clips and a cabinet plinth.
    for y in (0.835, 1.775):
        m.rod(steel, (-1.932, y, 1.178), (-1.812, y, 1.178), 0.015, 9)
    for i in range(12):
        a = tau * i / 12
        m.turn(ink, 1.453 + 0.078 * cos(a), 3.353 + 0.078 * sin(a), [(2.052, 0.006), (2.057, 0.006)], 6)
    for t in (-1, 1):
        x = t * 1.635
        m.rod(steel, (x, 1.954, 0.893), (x, 1.954, 1.381), 0.012, 8)
        for h in (0.921, 1.35):
            m.rod(steel, (x, 1.95, h), (x, 2.02, h), 0.013, 8)
    for z in (1.086, 1.963):
        m.rod(steel, (1.453, 3.69, z), (1.453, 3.901, z), 0.019, 8)
    m.box(cedar, 1.364, 0.455, 0.024, 1.181, 0.67, 0.048)
    m.box(steel, -1.489, 3.663, 0.616, 0.216, 0.203, 0.222)
    m.turn(trim, -1.489, 3.163, [(0, 0.188), (0.016, 0.187)], 16)
    for j in range(2):
        v = 1.084 + 0.434 * j
        m.box(linen if j else rice, -1.821, v, 0.952, 0.043, 0.358, 0.483)
        for z in (0.749, 0.77):
            m.box(corn, -1.8, v, z, 0.009, 0.357, 0.012)
    place_many(
        m,
        "Bath   /   shower, WC and washbasin",
        [(s * 65 / 6, 34.88, z, 0, None) for z in stories for s in (-1, 1)],
    )


def laundry():
    m = Mesh()
    utility_lighting(m)
    for j in range(4):
        x = (j - 1.5) * 0.873
        m.box(ink, x, 3.396, 0.038, 0.77, 0.712, 0.076)
        m.box(trim, x, 3.396, 0.548, 0.82, 0.736, 1.066)
        m.box(steel, x, 3.02, 0.935, 0.777, 0.044, 0.165)
        m.box(ink, x + 0.177, 2.994, 0.938, 0.274, 0.018, 0.082)
        m.box(jade, x + 0.169, 2.981, 0.941, 0.171, 0.017, 0.041)
        m.rod(trim, (x - 0.221, 3.013, 0.933), (x - 0.221, 2.953, 0.933), 0.061, 12)
        # Each successive bezel seats just inside the preceding front face.
        for i, c in enumerate([steel, dark, visor]):
            front = 2.97 - i * 0.013
            back = 3.032 if i == 0 else front + 0.018
            # The shell closes against the appliance or preceding disc.
            # Preserve the complete front and cylindrical contact edges.
            ring = Mesh()
            radius = 0.318 - i * 0.039
            ring.turn(c, 0, 0, [(-back, radius), (-front, radius)], 20, caps=(False, True))
            m.add(c, [(x + u, -w, 0.5 + v) for u, v, w in ring.v], ring.f, True)
        m.arch(soft, x, 2.949, 0.5, 0.168, 0.168, 0.015, 0.029, 14, 0.116 * pi, 0.774 * pi)
        m.box(steel, x, 3.021, 0.143, 0.672, 0.022, 0.072)
        m.box(ash, x, 3.389, 1.108, 0.87, 0.806, 0.056)
        for t in range(3):
            puff(m, (jade, petal, linen)[(t + j) % 3], x, 3.38, 1.199 + t * 0.11, 0.531, 0.411, 0.122, n=12)
    for s in (-1, 1):
        m.box(oak, s * 1.685, 1.66, 0.87, 0.76, 1.849, 0.076)
        for k in (-1, 1):
            for t in (-1, 1):
                m.rod(
                    ink,
                    (s * 1.685 + k * 0.309, 1.654 + t * 0.768, 0),
                    (s * 1.685 + k * 0.309, 1.654 + t * 0.768, 0.841),
                    0.023,
                )
        for i in range(4):
            m.turn(
                (jade, bluepaint, petal, rice)[i],
                s * 1.786,
                1.166 + i * 0.224,
                [(0.908, 0.084), (1.135, 0.089), (1.211, 0.033), (1.266, 0.033)],
                12, caps=(False, False),
            )
            m.turn(trim, s * 1.786, 1.166 + i * 0.224, [(1.246, 0.037), (1.29, 0.036)], 10)
    place_many(
        m,
        "Laundry   /   four drums and folding tables",
        [(-13 / 6, 34.88, z, 0, None) for z in stories],
        bevel=0.003,
        segments=1,
    )


def kitchen():
    m = Mesh()
    utility_lighting(m)
    m.box(teak, 0.366, 3.409, 0.046, 3.32, 0.633, 0.092)
    m.box(ink, -1.689, 3.351, 0.029, 0.651, 0.72, 0.058)
    m.box(tile, 1.389, 3.755, 1.265, 1.272, 0.041, 0.972)
    for j in range(5):
        x = (j - 1.45) * 0.68
        m.box(cedar, x, 3.398, 0.38, 0.664, 0.726, 0.733)
        if j < 2:
            m.box(cedar, x, 3.054, 0.82, 0.664, 0.061, 0.16)
            m.box(cedar, x, 3.69, 0.82, 0.664, 0.102, 0.16)
        else:
            m.box(cedar, x, 3.398, 0.82, 0.664, 0.726, 0.16)
        m.box(ash, x, 3.017, 0.467, 0.615, 0.054, 0.752)
        m.box(ink, x, 2.976, 0.749, 0.279, 0.043, 0.025)
    sink(m, -0.868, 3.312, 0.9525, (-1.335, 2.046, 2.971, 3.785))
    for i in range(7):
        m.box(steel, -0.514 + i * 0.054, 3.297, 0.957, 0.028, 0.457, 0.012)
    for i in range(5):
        u = 0.581
        v = 3.366
        h = 0.9525 + 0.026 * i
        m.turn(
            rice,
            u,
            v,
            [(h, 0.104), (h + 0.022, 0.136), (h + 0.058, 0.151), (h + 0.063, 0.15), (h + 0.016, 0.097)],
            16,
        )
        m.turn(corn, u, v, [(h + 0.046, 0.148), (h + 0.052, 0.15)], 16)
    for s in (-1, 1):
        for v in (3.319, 3.389):
            m.rod(ink, (0.125 + s * 0.129, v, 1.116), (0.125 + s * 0.222, v, 1.154), 0.012, 8)
        m.rod(ink, (0.125 + s * 0.22, 3.312, 1.154), (0.125 + s * 0.22, 3.396, 1.154), 0.013, 9)
    m.box(ink, 1.451, 3.337, 0.964, 1.008, 0.626, 0.031)
    for i in (-1, 1):
        for j in (-1, 1):
            m.turn(sill, 1.451 + 0.219 * i, 3.342 + 0.159 * j, [(0.979, 0.132), (0.989, 0.132)], 12, caps=(False, True))
            m.turn(ink, 1.451 + 0.219 * i, 3.342 + 0.159 * j, [(0.988, 0.113), (0.993, 0.114)], 12, caps=(False, True))
    m.frustum(steel, 1.512, 3.394, 1.932, 2.149, 1.079, 0.733, 0.59, 0.415)
    m.box(iron, 1.512, 3.394, 1.929, 1.111, 0.759, 0.057)
    m.box(steel, 1.512, 3.394, 2.694, 0.577, 0.41, 1.195)
    for i in range(13):
        m.box(steel, 1.506 + 0.071 * (i - 6), 3.477, 1.899, 0.048, 0.42, 0.012)
    m.box(nightlight, 1.512, 3.145, 1.898, 0.706, 0.084, 0.014)
    for j in range(4):
        m.rod(trim if j else petal, (1.637 + j * 0.064, 3.021, 1.927), (1.637 + j * 0.064, 3.004, 1.927), 0.014, 8)
    m.turn(jade, 0.125, 3.354, [(0.9525, 0.127), (0.981, 0.146), (1.17, 0.153), (1.187, 0.128)], 14)
    m.turn(steel, 0.125, 3.354, [(1.187, 0.148), (1.21, 0.125), (1.227, 0.037)], 14)
    m.turn(ink, 0.125, 3.354, [(1.225, 0.028), (1.255, 0.029)], 10)
    m.box(trim, -1.689, 3.351, 1.005, 0.704, 0.781, 1.981)
    for h, size in ((0.58, 1.09), (1.568, 0.837)):
        m.box(sill, -1.689, 2.921, h, 0.697, 0.078, size)
        m.box(steel, -1.412, 2.854, h, 0.044, 0.063, 0.475)
    for i in range(3):
        m.box(prints[i], -1.855 + 0.126 * i, 2.869, 1.552 + 0.168 * cos(3 * i), 0.09, 0.032, 0.137)
    m.box(ash, 1.107, 1.349, 0.846, 1.793, 0.921, 0.066)
    for s in (-1, 1):
        for t in (-1, 1):
            m.frustum(cedar, 1.107 + s * 0.794, 1.349 + t * 0.339, 0, 0.821, 0.059, 0.066, 0.085, 0.085)
    for i in range(4):
        m.turn(trim, 1.566, 1.28, [(0.879 + i * 0.024, 0.093), (0.915 + i * 0.024, 0.15)], 12)
    m.box(oak, 0.823, 1.431, 0.894, 0.533, 0.388, 0.03, 0.167)
    plant(m, 1.747, 1.614, 0.884, 0.386)
    for i in range(4):
        m.ell(
            (petal, tomato, citrus, celery)[i],
            0.851 + 0.099 * cos(i * 1.572),
            1.43 + 0.098 * sin(i * 1.572),
            0.967,
            0.064,
            0.067,
            0.063,
            9,
        )
    # Utensil rail, recipe cards, crockery and a small drying cloth.
    board = Mesh()
    message_board(board, 0, 0, 0, 1.586)
    join(m, board, 2.006, 1.649, 1.941, -pi / 2)
    m.rod(steel, (1.946, 1.539, 1.334), (1.946, 3.089, 1.334), 0.018)
    for i in range(4):
        y = 2.193 + i * 0.163
        m.rod(cedar, (1.954, y, 1.343), (1.911, y, 1.118), 0.014, 8)
        m.ell(oak, 1.911, y, 1.076, 0.021, 0.048, 0.072, 7)
        m.rod(steel, (1.954, y, 1.337), (2.094, y, 1.337), 0.011, 7)
    m.box(corn, 1.936, 1.832, 1.14, 0.038, 0.311, 0.411)
    m.box(rice, 1.912, 1.831, 0.981, 0.011, 0.318, 0.025)
    m.box(iron, 2.064, 2.334, 0.149, 0.036, 2.708, 0.273)
    m.box(ash, -1.943, 1.773, 1.427, 0.276, 2.014, 0.059)
    m.box(ash, -1.943, 1.773, 1.951, 0.276, 2.014, 0.059)
    for j in range(7):
        y = 0.997 + 0.257 * j
        m.turn(rice, -1.926, y, [(1.456, 0.076), (1.646, 0.076), (1.674, 0.066)], 10, caps=(False, False))
        m.turn(cedar, -1.926, y, [(1.674, 0.079), (1.697, 0.076)], 10)
        m.turn(jade, -1.926, y, [(1.532, 0.078), (1.581, 0.078)], 10)
        m.turn(prints[j], -1.926, y, [(1.98, 0.057), (2.081, 0.094)], 10)
    for i in range(4):
        m.rod(
            teak,
            (0.851 + 0.099 * cos(i * 1.572), 1.43 + 0.098 * sin(i * 1.572), 1.021),
            (0.841 + 0.099 * cos(i * 1.572), 1.43 + 0.098 * sin(i * 1.572), 1.06),
            0.004,
            5,
        )
    for v in (1.552, 3.069):
        m.rod(steel, (1.946, v, 1.334), (2.095, v, 1.334), 0.012, 8)
    place_many(
        m,
        "Tea kitchen   /   hob, prep counter and fridge",
        [(13 / 6, 34.88, z, 0, None) for z in stories],
        bevel=0.003,
        segments=1,
    )
    at_house('Kitchen pendant', 1.753, 36.507, 6.988, 119, 1.702)
