"""Facing brickwork, aperture frames, rails and dormitory roofs."""

from math import cos, pi, sin, tau

from craft import Mesh, bronze, bulb, gold, iron, ivory, shade, sill, trim
from joinery import Form
from lodgings.site import (
    blue,
    bronzed,
    cedar,
    dove,
    jamb,
    panes,
    plaster,
    plinth,
    repeat,
    reveal,
    ribbon,
    soft,
    steel,
    stories,
    zinc,
)


def window(m, x, y, z, width, height, glaze, frame=ivory, fan=0, doubles=True, *, drip=False):
    # Sash with a glazed arched fanlight and a continuous projecting sill.
    m.box(glaze, x, y, z + height / 2, width - 0.038, 0.028, height - 0.044)
    for dx in [-width / 2, width / 2]:
        m.box(frame, x + dx, y - 0.012, z + height / 2, 0.071, 0.148, height + 0.076)
    if doubles:
        m.box(frame, x, y - 0.017, z + height / 2, 0.056, 0.087, height - 0.013)
    for h in (0, height * 0.482, height):
        m.box(frame, x, y - 0.018, z + h, width - 0.022, 0.084, 0.067)
    if fan:
        m.arch(frame, x, y - 0.015, z + height, width / 2, fan, 0.069, 0.149, 18)
        fanpts = [(x + width / 2 * cos(i * pi / 18), z + height + fan * sin(i * pi / 18)) for i in range(19)]
        m.polygon(glaze, fanpts, y, 0.034)
    if drip:
        # Folded bronze pressure strips stop just short of the jambs.
        # The high crown conceals the meeting of rail and centre stile.
        h = z + height * 0.482
        for v, sign in ((-0.06, -1), (0.024, 1)):
            profile = [(-0.022, 0), (-0.012, 0.011), (0.013, 0.011), (0.022, 0)]
            ends = [
                (x + s * (width / 2 - 0.0355), y + v + sign * d, h + dz)
                for s in (-1, 1) for dz, d in profile
            ]
            faces = [(j, j + 4, j + 5, j + 1) for j in range(3)]
            m.add(bronzed, ends, faces if sign < 0 else [f[::-1] for f in faces])
        # Sloping nose and a recessed throat. The return and the underside
        # stay above the washroom tile, even in the lowest corner.
        # Keep the original 55 mm projection. A deeper nose clips the
        # walking capsule beside the two long courtyard walls.
        profile = [
            (0.092, -0.084), (0.092, -0.020), (-0.091, -0.020),
            (-0.142, -0.031), (-0.142, -0.084), (-0.125, -0.084),
            (-0.116, -0.073), (-0.107, -0.084),
        ]
        section = Mesh()
        section.polygon(frame, [(y + v, z + h) for v, h in profile], 0, width + 0.206)
        m.add(frame, [(x - b, a, c) for a, b, c in section.v], section.f)
    else:
        m.box(frame, x, y - 0.025, z - 0.052, width + 0.206, 0.234, 0.064)


def wall_aperture(m, x, y, z, h=3.50):
    """A full opening in the room wall, including the fanlight and clerestories."""
    cap = z + 2.28
    fan = 0.49
    m.box(dove, x, y + 0.125, z + 0.452, 5.19, 0.228, 0.904)
    for side in (-1, 1):
        m.box(dove, x + side * 2.418, y + 0.125, z + 1.838, 0.377, 0.228, 1.887)
        m.box(dove, x + side * 1.177, y + 0.125, z + 1.832, 0.743, 0.228, 1.873)
        m.box(dove, x + side * 1.896, y + 0.125, z + 1.232, 0.738, 0.227, 0.66)
        m.box(dove, x + side * 1.896, y + 0.125, z + 2.544, 0.722, 0.228, 0.436)
        window(m, x + side * 1.894, y + 0.104, z + 1.565, 0.736, 0.76, soft, doubles=False)
        for level in (1.549, 2.326):
            m.box(trim, x + side * 1.894, y + 0.231, z + level, 0.756, 0.099, 0.075)
        m.box(steel, x + side * 1.894, y + 0.295, z + 1.589, 0.147, 0.053, 0.018)
    m.box(dove, x, y + 0.125, z + 2.769 + (h - 2.769) / 2, 5.203, 0.231, h - 2.786)
    for i in range(18):
        t0, t1 = pi * i / 18, pi * (i + 1) / 18
        pts = [(x + 0.815 * cos(t), cap + fan * sin(t)) for t in (t1, t0)]
        pts += [(a, z + 2.78) for a, b in reversed(pts.copy())]
        m.polygon(dove, pts, y + 0.125, 0.228)
    window(m, x, y + 0.111, z + 0.903, 1.644, 1.377, soft, trim, fan)
    for a in [-2.26, -1.52, 1.52, 2.26, -0.845, 0.845]:
        m.box(
            trim,
            x + a,
            y + 0.218,
            z + (1.949 if abs(a) > 1 else 1.58),
            0.093,
            0.103,
            0.875 if abs(a) > 1 else 1.494,
        )
    m.arch(trim, x, y + 0.233, cap, 0.797, 0.473, 0.083, 0.108)
    m.box(trim, x, y + 0.237, z + 0.886, 1.889, 0.19, 0.091)
    for a in (-0.059, 0.059):
        m.box(sill, x + a, y + 0.214, z + 1.37, 0.029, 0.085, 0.159)


def rail(m, x, y, z):
    m.box(reveal, x, y - 0.336, z - 0.088, 1.927, 0.732, 0.144)
    m.box(ribbon, x, y - 0.372, z - 0.012, 1.978, 0.767, 0.074)
    for side in (-1, 1):
        m.box(bronzed, x + side * 0.921, y - 0.351, z + 0.932, 0.047, 0.671, 0.067)
        m.box(bronzed, x + side * 0.921, y - 0.351, z + 0.105, 0.036, 0.671, 0.032)
        for i in range(5):
            m.box(bronzed, x + side * 0.921, y - 0.143 * i, z + 0.509, 0.027, 0.028, 0.844)
    for h, w in ((0.116, 0.036), (0.876, 0.026), (0.944, 0.051)):
        m.box(bronzed, x, y - 0.677, z + h, 1.94, 0.046, w)
    for i in range(15):
        m.box(bronzed, x + (i - 7) * 0.1315, y - 0.68, z + 0.507, 0.022, 0.026, 0.854)


def dorm_facade():
    m = Mesh()
    for i in (-2, -1, 1, 2):
        y = -0.5 if abs(i) == 2 else 0.0
        x = i * 5.2
        m.box(plinth, x, y + 0.14, 0.114, 5.22, 0.497, 0.248)
        for level, z in enumerate(stories):
            wall_aperture(m, x, y, z)
            if not level:
                # The outer stone arch meets the sash arch at y + 0.0215.
                m.arch(ribbon, x, y - 0.0735, z + 2.28, 0.866, 0.541, 0.105, 0.19)
                for side in (-1, 1):
                    m.box(jamb, x + side * 0.926, y - 0.035, z + 1.59, 0.119, 0.193, 1.43)
                    m.box(ribbon, x + side * 0.926, y - 0.101, z + 2.28, 0.183, 0.16, 0.129)
            if level:
                rail(m, x, y, z)
            for h, depth, height, material in [
                (3.037, 0.37, 0.079, reveal),
                (3.183, 0.42, 0.231, ribbon),
                (3.322, 0.473, 0.064, plinth),
                (3.418, 0.39, 0.142, jamb),
            ]:
                m.box(material, x, y + 0.001, z + h, 5.218 + (depth - 0.42) * 0.19, depth, height)
        for q in (-2.47, 2.47):
            m.box(ribbon, x + q, y - 0.055, 7.24, 0.212, 0.165, 14.30)
        if abs(i) == 2:
            m.box(plaster, x - (2.57 if i > 0 else -2.57), -0.141, 7.231, 0.17, 0.72, 14.4)
            m.frustum(blue, x, 2.78, 14.673, 15.563, 5.67, 7.16, 2.46, 3.33)
    for side in (-1, 1):
        m.box(jamb, side * 5.2, 3.82, 14.521, 10.79, 8.32, 0.225)
        m.frustum(blue, side * 7.74, 3.81, 14.613, 15.413, 10.739, 8.472, 9.71, 6.427)
    # The central lantern has three storeys of glazing beneath a ribbed barrel.
    m.box(plinth, 0, -1.02, 0.222, 5.24, 2.363, 0.45)
    for s in (-1, 1):
        m.box(plaster, s * 2.536, -0.953, 7.315, 0.21, 2.342, 14.63)
        m.box(jamb, s * 2.457, -2.073, 7.413, 0.304, 0.457, 14.734)
        m.box(ribbon, s * 2.143, -2.106, 7.277, 0.149, 0.39, 14.433)
        m.box(plinth, s * 2.321, -2.062, 0.237, 0.706, 0.476, 0.470)
        m.box(bronzed, s * 1.941, -2.094, 1.738, 0.278, 0.194, 2.603)
        # Brackets spring from the jambs into the cantilevered copper canopy.
        pts = [(-2.238, 2.427)]
        pts.extend([(-3.099 + 0.861 * cos(a * pi / 32), 2.427 + 0.789 * sin(a * pi / 32)) for a in range(1, 17)])
        pts.extend([(-3.096, 3.255), (-2.201, 3.255), (-2.201, 2.427)])
        brack = Mesh()
        # Wind the top face upwards against the bearing plate.
        brack.polygon(ribbon, pts[::-1], 0, 0.29)
        m.add(ribbon, [(s * 2.293 - b, a, c) for a, b, c in brack.v], brack.f)
        # The paired glazed doors open inward alongside the entry route.
        for t in (-1, 1):
            m.box(bronzed, s * 1.046, -1.59 + t * 0.495, 1.717, 0.079, 0.066, 2.513)
        m.box(soft, s * 1.046, -1.59, 1.717, 0.033, 0.961, 2.385)
        for h in (0.552, 1.327, 2.891):
            m.box(bronzed, s * 1.046, -1.59, h, 0.082, 1.061, 0.079)
        m.rod(gold, (s * 0.966, -1.237, 1.271), (s * 0.966, -1.237, 1.737), 0.019, 10)
        for h in (1.291, 1.719):
            m.rod(bronze, (s * 0.963, -1.237, h), (s * 1.046, -1.237, h), 0.014, 9)
        for a in (1.064, 1.806):
            m.box(bronzed, s * a, -2.104, 1.718, 0.064, 0.148, 2.52)
        m.box(ribbon, s * 1.842, -2.04, 8.788, 0.135, 0.338, 11.585)
        m.box(soft, s * 1.423, -2.151, 1.715, 0.774, 0.118, 2.51)
        m.box(steel, s * 1.422, -2.236, 1.351, 0.814, 0.056, 0.064)

        m.box(reveal, s * 1.14, -2.076, 3.275, 2.32, 0.248, 0.645)
        m.box(jamb, s * 0.067, -2.181, 9.119, 0.139, 0.182, 10.219)
        m.box(cedar, s * 1.14, -2.254, 3.288, 2.06, 0.115, 0.357)
        for k, z in enumerate(stories[1:]):
            m.box(plaster, s * 2.471, -1.069, z + 1.462, 0.313, 1.878, 3.46)
            m.box(panes, s * 2.656, -1.073, z + 1.641, 0.118, 0.803, 1.478)
            m.box(ivory, s * 2.693, -1.104, z + 1.612, 0.124, 0.856, 0.063)
            for x0, w0 in ((0.21, 0.42), (2.146, 0.738)):
                m.box(jamb, s * x0, -2.093, z + 1.531, w0, 0.186, 3.373)
            m.box(jamb, s * 1.132, -2.093, z + 0.111, 1.487, 0.186, 0.283)
            m.box(jamb, s * 1.132, -2.093, z + 2.974, 1.487, 0.186, 0.54)
            window(m, s * 1.103, -2.136, z + 0.238, 1.402, 2.477, soft, bronzed)
            m.box(ribbon, s * 1.127, -2.19, z - 0.091, 2.653, 0.435, 0.421)
    for x in (-2.5, 2.5):
        m.box(ribbon, x, -2.313, 9.037, 0.199, 0.166, 11.216)
    for h, w, d, t, material in (
        (3.397, 5.607, 2.513, 0.184, plinth),
        (3.54, 5.674, 2.588, 0.161, ribbon),
        (3.659, 5.732, 2.603, 0.074, jamb),
    ):
        m.box(material, 0, -3.108, h, w, d, t)
    m.box(bulb, 0, -3.311, 3.293, 2.53, 0.093, 0.025)
    m.box(ivory, 0, -2.991, 0.223, 4.681, 1.778, 0.445)
    for j in range(3):
        z = 0.446 - 0.139 * j
        m.box(shade, 0, -3.877 - j * 0.348, z / 2, 3.98, 0.357, z)
        m.box(ivory, 0, -4.037 - j * 0.348, z - 0.018, 3.984, 0.061, 0.042)
    for s in (-1, 1):
        m.box(jamb, s * 2.139, -4.213, 0.233, 0.237, 1.145, 0.473)
    m.box(plinth, 0, -1.048, 14.366, 5.41, 2.957, 0.301)
    m.box(jamb, 0, -1.088, 14.566, 5.61, 3.072, 0.122)
    m.arch(blue, 0, 2.739, 14.62, 2.711, 1.906, 0.143, 10.879, 40)
    m.arch(zinc, 0, -2.724, 14.624, 2.691, 1.865, 0.148, 0.157, 40)
    for j in range(1, 13):
        m.arch(blue, 0, -2.66 + 0.818 * j, 14.617, 2.842, 2.041, 0.041, 0.053, 32)
    cap = [(2.71 * cos(t * pi / 36), 14.612 + 1.929 * sin(t * pi / 36)) for t in range(37)]
    for y in (-2.327, 7.71):
        m.polygon(jamb, cap, y, 0.204)
    # Bronze U and small bosses on the pediment.
    m.arch(gold, 0, -2.476, 15.516, 0.316, 0.294, 0.086, 0.076, 18, pi, tau)
    for s in (-1, 1):
        m.box(gold, 0.359 * s, -2.476, 15.652, 0.086, 0.074, 0.285)
        m.ell(gold, 0.359 * s, -2.476, 15.787, 0.066, 0.057, 0.071, 8)
    repeat(m, "Entrance, balconies and barrel vault")


def balcony_cap(m, x, y, z):
    """A single mitred bronze cover returns to the wall at both ends."""
    profile = [
        (-0.034, 0.965), (0.034, 0.965), (0.034, 0.981),
        (0.026, 0.991), (0, 0.995), (-0.026, 0.991), (-0.034, 0.981),
    ]
    rings = [
        [(x + s * (0.921 - u), y + (0.012 if end else u - 0.677), z + h) for u, h in profile]
        for s, end in ((-1, True), (-1, False), (1, False), (1, True))
    ]
    m.skin(bronzed, rings, smooth=False)
    # Cast shoes bolt the lower rail to the stone ledge. The ferrules flare
    # out over the welds at the foot of every upright.
    for i in range(-7, 8):
        u = x + i * 0.1315
        if abs(i) in (0, 4, 7):
            m.turn(iron, u, y - 0.68, [(z + 0.025, 0.044), (z + 0.04, 0.044), (z + 0.098, 0.024)],
                   8, caps=(False, False))
        m.turn(bronze, u, y - 0.68, [(z + 0.134, 0.028), (z + 0.162, 0.020)],
               8, flat_caps=True, caps=(False, True))
    for s in (-1, 1):
        u = x + s * 0.921
        m.turn(bronze, u, y - 0.677, [(z + 0.953, 0.057), (z + 0.992, 0.057), (z + 1.009, 0.039)],
               10, flat_caps=True)
        for i in range(1, 5):
            m.turn(bronze, u, y - 0.143 * i, [(z + 0.121, 0.029), (z + 0.149, 0.022)],
                   8, flat_caps=True, caps=(False, True))


def porch_drainage(m):
    # Open ogee gutter. The throat meets the existing rolled edge of the
    # fascia. Three hangers between the two outlets support the long run.
    profile = [
        (-4.572, 3.651), (-4.572, 3.618), (-4.551, 3.579), (-4.523, 3.562),
        (-4.46, 3.562), (-4.424, 3.594), (-4.424, 3.65), (-4.433, 3.65),
        (-4.433, 3.6), (-4.465, 3.572), (-4.52, 3.572), (-4.544, 3.586),
        (-4.563, 3.62), (-4.563, 3.651),
    ]
    m.skin(zinc, [[(x, y, z) for y, z in profile] for x in (-2.86, -1.41, 0, 1.41, 2.86)], smooth=False)
    m.rod(iron, (-2.865, -4.569, 3.65), (2.865, -4.569, 3.65), 0.012, 8, flat_caps=True)
    for x in (-1.41, 0, 1.41):
        m.pipe(bronzed, [(x, -4.381, 3.529), (x, -4.524, 3.553), (x, -4.562, 3.577),
                         (x, -4.58, 3.614), (x, -4.577, 3.648)], 0.012, 8)
    for s in (-1, 1):
        x = s * 2.55
        # Drop past the front edge, then turn back under the soffit. Both
        # leaders follow the outer jambs, clear of the brackets and stairs.
        m.turn(iron, x, -4.491, [(3.457, 0.05), (3.479, 0.05), (3.557, 0.069), (3.568, 0.069)],
               12, caps=(False, False))
        m.pipe(zinc, [
            (x, -4.491, 3.465), (x, -4.491, 3.265), (x, -4.451, 3.208),
            (x, -4.381, 3.184), (x, -2.491, 3.151), (x, -2.422, 3.125),
            (x, -2.36, 3.048), (x, -2.36, 0.069), (x, -2.36, 0.008),
        ], 0.042, 12)
        # Two pipe straps and a ground socket on each jamb.
        for z in (0.62, 2.848):
            m.turn(iron, x, -2.36, [(z - 0.017, 0.049), (z + 0.017, 0.049)], 12, flat_caps=True)
            m.box(iron, x, -2.31, z, 0.039, 0.042, 0.026)
        m.turn(bronzed, x, -2.36, [(0, 0.057), (0.183, 0.057), (0.204, 0.046)],
               12, flat_caps=True, caps=(False, True))


def entrance_lights(m):
    # Glazed strip with folded brass reflectors and crimped end caps.
    for s in (-1, 1):
        m.box(bronzed, 1.266 * s, -3.311, 3.282, 0.045, 0.156, 0.046)
        m.rod(bronze, (-1.26, -3.311 + 0.057 * s, 3.283), (1.26, -3.311 + 0.057 * s, 3.283),
              0.014, 10, flat_caps=True)
        # The opal wall lights and their old cap plates live on the garden
        # mesh. The new lantern stiles touch both plates from the outside.
        x = s * 2.257
        for t in (-1, 1):
            u = x + 0.096 * t
            m.rod(bronze, (u, -2.458, 1.719), (u, -2.458, 2.2), 0.011, 8, flat_caps=True)
        m.frustum(bronzed, x, -2.401, 2.2245, 2.279, 0.226, 0.19, 0.091, 0.054)
        m.turn(bronze, x, -2.401, [(2.279, 0.026), (2.308, 0.02), (2.317, 0.012)],
               10, flat_caps=True, caps=(False, True))
        m.frustum(bronzed, x, -2.401, 1.663, 1.6935, 0.099, 0.066, 0.221, 0.185)
    for x in (-0.809, 0, 0.809):
        m.box(iron, x, -3.311, 3.274, 0.021, 0.145, 0.014)


def quadrangle_roofs():
    m = Form()
    # Two deep return wings surround the shared lawn. Broad walks connect the
    # four corner entrances through both flanks of the court.
    for side in (-1, 1):
        x = side * 9.91

        # Keep the plinth under the occupied slab. The old upstand buried the
        # ground-floor skirting, rug edges and chair feet by 124.5 mm.
        m.box(plinth, x, 20.524, 0.116, 6.405, 24.964, 0.245)
        m.box(ribbon, x, 20.484, 14.474, 6.636, 25.265, 0.229)
        m.frustum(blue, x, 20.427, 14.585, 15.409, 6.61, 25.39, 4.582, 24.046)
        for j in range(4):
            m.box(zinc, x + (-1.5 + j) * 1.043, 20.427, 15.419, 0.027, 24.046, 0.042)
        m.box(ivory, x, 20.427, 15.413, 3.298, 23.773, 0.027)
        m.box(zinc, x, 20.427, 15.444, 2.931, 23.631, 0.052)
        for yy in (10.91, 29.78):
            m.box(jamb, x, yy, 15.542, 1.786, 1.5, 0.314)
            m.box(iron, x, yy, 15.728, 1.664, 1.322, 0.084)
            m.box(zinc, x, yy, 15.811, 1.861, 1.553, 0.091)
            for k in range(9):
                m.box(sill, x - 0.716 + k * 0.179, yy, 15.861, 0.073, 1.326, 0.019)

    m.frustum(blue, 0, 36.012, 14.522, 15.439, 26.65, 6.535, 24.511, 4.673)
    m.box(ribbon, 0, 36.01, 14.436, 26.465, 6.473, 0.221)
    m.box(plinth, 0, 36.012, 0.116, 26.218, 6.223, 0.245)
    m.box(ivory, 0, 36.012, 15.444, 23.911, 3.49, 0.028)
    m.box(sill, 0, 36.012, 15.467, 23.774, 3.266, 0.026)
    for i in range(6):
        m.box(zinc, (i - 2.5) * 3.63, 36.619, 15.482, 0.853, 1.152, 0.176)
        m.box(reveal, (i - 2.5) * 3.63, 36.619, 15.619, 0.754, 1.039, 0.124)
        m.box(blue, (i - 2.5) * 3.63, 36.619, 15.714, 0.827, 1.121, 0.079)
    # Keep the entrance door mesh intact. Bearing plates span the 50 mm
    # between the two stone brackets and the underside of the porch roof.
    for side in (-1, 1):
        m.rounded(ribbon, side * 2.293, -2.65, 3.28, 0.348, 0.99, 0.05, 0.055, 0.008, 3)
    # A rolled rain edge and a fine shadow bead run along the canopy fascia.
    m.rod(zinc, (-2.86, -4.41, 3.663), (2.86, -4.41, 3.663), 0.024, 12, flat_caps=True)
    m.rod(reveal, (-2.832, -4.403, 3.583), (2.832, -4.403, 3.583), 0.014, 10, flat_caps=True)
    porch_drainage(m)
    entrance_lights(m)
    for i in (-2, -1, 1, 2):
        for z in stories[1:]:
            balcony_cap(m, i * 5.2, -0.5 if abs(i) == 2 else 0, z)
    repeat(m, "Seamed roofs and ventilation cowls")
