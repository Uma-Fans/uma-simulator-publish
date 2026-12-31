"""Beds, curtains, desks and personal belongings in the twin room."""

from math import cos, pi, sin, sqrt, tau

from craft import Mesh, bronze, gold, iron, ivory, oak, sill, teak, trim
from joinery import Form
from lodgings.bedrooms import raised_case, wardrobe
from lodgings.fittings import cushion, patch, pillow, repeat_room
from lodgings.site import (
    ash,
    bluepaint,
    bronzed,
    cedar,
    celery,
    citrus,
    corn,
    cotton,
    flax,
    forest,
    ink,
    jade,
    join,
    leaf,
    linen,
    night_glow,
    orchid,
    peppermint,
    petal,
    rice,
    rng,
    steel,
    thistle,
    wool,
)


def bedding():
    m = Form()
    for s in (-1, 1):
        x = 1.725 * s
        m.box(wool, x - s * 0.007, 1.248, 0.008, 1.252, 2.308, 0.016)
        m.box(rice, x - s * 0.007, 1.248, 0.018, 1.216, 2.269, 0.004)
        m.box(wool, x - s * 0.007, 1.248, 0.023, 1.19, 2.237, 0.006)
        m.box(teak, x, 1.206, 0.214, 1.055, 2.07, 0.338)
        m.box(steel, x, 1.206, 0.357, 1.143, 2.113, 0.087)
        for dx in [-0.563, 0.563]:
            for y, h in [(0.142, 1.097), (2.273, 0.527)]:
                m.turn(steel, x + dx, y, [(0.026, 0.033), (h - 0.018, 0.033), (h, 0.034), (h + 0.008, 0.023)], 10)
        m.box(steel, x, 2.272, 0.432, 1.115, 0.054, 0.144)
        m.arch(steel, x, 0.134, 0.467, 0.786, 0.689, 0.029, 0.044, 22, pi * 0.244, pi * 0.756)
        for d in range(-2, 3):
            pos = d * 0.182
            top = 0.473 + 0.698 * sqrt(1 - (pos / 0.794) ** 2)
            m.rod(steel, (x + pos, 0.139, 0.394), (x + pos, 0.139, top), 0.013)
        m.rod(steel, (x - 0.196, 0.139, 0.911), (x + 0.196, 0.139, 0.911), 0.015)
        cushion(m, cotton, x, 1.186, 0.479, 1.086, 2.08, 0.233)
        # Soft duvet: a curved edge hangs beyond the box spring and rolls over the end.
        folds = []
        for j in range(28):
            a = j / 27
            end = max(0, (a - 0.825) / 0.175)
            y = 0.51 + 1.741 * min(a / 0.825, 1) + 0.085 * sin(end * pi / 2)
            row = []
            for i in range(27):
                t = (i - 13) / 13
                drop = max(0, (abs(t) - 0.68) / 0.32)
                u = x + max(-1, min(1, t / 0.68)) * 0.512
                u += 0.101 * sin(drop * pi / 2) * (1 if t > 0 else -1)
                z = (
                    0.652
                    - 0.236 * drop * drop
                    - 0.181 * end * end
                    + 0.018 * cos(14 * a + 3 * t + s)
                    + 0.012 * cos(17 * t + 7 * a)
                )
                row.append((u, y + 0.015 * sin(t * 10 + s), z))
            folds.append(row)
        patch(m, linen, folds)
        # Room 201 has two contrasting throws propped against a taller
        # pillow. Their toes sit in the fold between the duvet and bolster.
        pillow(m, cotton, x, 0, 0.884, [
            (0.593, 0.312, 0.436, 0.77), (0.62, 0.278, 0.462, 0.934),
            (0.685, 0.242, 0.439, 1), (0.827, 0.182, 0.387, 1),
            (0.943, 0.178, 0.336, 0.965), (0.981, 0.19, 0.311, 0.926),
            (1.014, 0.212, 0.259, 0.672),
        ], 24)
        for t, fabric in ((-1, corn if s < 0 else thistle), (1, citrus if s < 0 else peppermint)):
            crest = (0.927 if s < 0 else 1.006) - 0.026 * t
            pillow(m, fabric, x + t * 0.239, 0, 0.476, [
                (0.594, 0.471, 0.488, 0.67), (0.62, 0.465, 0.491, 0.917),
                (0.685, 0.4393, 0.496, 0.969), (0.722, 0.42575, 0.576, 0.996),
                (0.827, 0.3873, 0.612, 1), (crest - 0.044, 0.377, 0.578, 0.955),
                (crest - 0.015, 0.391, 0.546, 0.845), (crest, 0.419, 0.494, 0.613),
            ], 24)
        m.box(teak, s * 0.694, 1.682, 0.055, 0.515, 0.524, 0.11)
        cushion(m, celery, s * 0.694, 1.682, 0.267, 0.607, 0.612, 0.429)
        cushion(m, orchid, s * 1.302, 3.251, 0.534, 0.564, 0.579, 0.128)
        cushion(m, orchid, s * 1.133, 3.251, 0.903, 0.159, 0.572, 0.473)
    repeat_room(m, "Wrought beds, rugs, cushions and woven linens")


def curtains():
    m = Mesh()
    m.rod(bronze, (-1.217, 0.176, 2.864), (1.217, 0.176, 2.864), 0.014)
    for s in [-1, 1]:
        m.rod(bronze, (s * 1.112, -0.087, 2.848), (s * 1.112, 0.191, 2.848), 0.024)
        m.ell(rice, s * 1.212, 0.176, 2.861, 0.042, 0.024, 0.023, 10)
        folds = []
        for j in range(27):
            u = j / 26
            width = 0.149 + 0.392 * abs(u - 0.396) ** 0.841
            row = []
            for i in range(61):
                t = i / 60
                a = t * tau * 6 + s * 0.45 + 0.291 * sin(u * tau)
                x = s * (1.124 + width * (t - 0.919))
                y = 0.15 + (0.089 * width + 0.004) * sin(a)
                z = 0.987 + u * 1.832 + 0.018 * (1 - u) * cos(a)
                row.append((x, y, z))
            folds.append(row)
        patch(m, cotton, folds)
        for j in range(7):
            pos = folds[-1][j * 10][0]
            m.arch(bronze, pos, 0.177, 2.851, 0.026, 0.032, 0.008, 0.012, 14, 0, tau)
        m.rod(bluepaint, (s * 0.968, 0.189, 1.602), (s * 1.163, 0.177, 1.564), 0.026)
        m.box(ivory, (2.374 if s > 0 else -2.505), 2.713, 0.047, 0.029, 5.494, 0.092)
    m.box(trim, 0, -0.032, 0.05, 4.712, 0.042, 0.097)
    m.box(trim, 0, 2.72, 3.166, 4.746, 5.436, 0.036)
    m.box(steel, 0, 1.447, 3.11, 0.966, 0.781, 0.097)
    m.box(night_glow, 0, 1.447, 3.051, 0.916, 0.73, 0.041)
    repeat_room(m, "Linen drapes, holdbacks and ceiling pendant")


def bedside():
    cabinets = Mesh()
    small = Mesh()
    for s in [-1, 1]:
        x = s * 0.766
        raised_case(cabinets, teak, x, 0.32, 0.028, 0.8015, 0.631, 0.591)
        cabinets.box(cedar, x, 0.335, 0.832, 0.662, 0.654, 0.062)
        for z in [0.158, 0.402, 0.646]:
            cabinets.box(cedar, x, 0.622, z, 0.591, 0.041, 0.222)
            cabinets.box(iron, x, 0.679, z + 0.042, 0.232, 0.024, 0.024)
            for d in [-0.099, 0.099]:
                cabinets.box(iron, x + d, 0.652, z + 0.041, 0.017, 0.06, 0.018)
        # Tulip lamp, bent brass arm, porcelain dome, twin-bell alarm clock.
        x = s * 0.932
        small.turn(
            bronze,
            x,
            0.338,
            [
                (0.863, 0.141),
                (0.886, 0.136),
                (0.891, 0.097),
                (0.909, 0.073),
                (0.919, 0.047),
                (0.986, 0.041),
                (1.011, 0.016),
            ],
            20,
        )
        small.rod(gold, (x, 0.338, 0.991), (x - 0.106 * s, 0.338, 1.142), 0.012)
        small.rod(gold, (x - 0.106 * s, 0.338, 1.142), (x - 0.106 * s, 0.338, 1.213), 0.012)
        small.rod(gold, (x - 0.145 * s, 0.338, 1.215), (x, 0.338, 1.215), 0.013)
        small.turn(
            steel,
            x,
            0.338,
            [(1.183, 0.18), (1.201, 0.178), (1.235, 0.147), (1.253, 0.112), (1.263, 0.064), (1.265, 0.012)],
            22,
        )
        small.turn(night_glow, x, 0.338, [(1.17, 0.119), (1.182, 0.164)], 20)
        x = s * 0.753
        y = 0.542
        z = 0.975
        small.rod(steel, (x, y - 0.062, z), (x, y + 0.061, z), 0.095, 24)
        small.rod(rice, (x, y + 0.061, z), (x, y + 0.064, z), 0.079, 24)
        for i in range(12):
            a = tau * i / 12
            small.box(iron, x + 0.066 * sin(a), y + 0.066, z + 0.066 * cos(a), 0.006, 0.005, 0.008)
        for dx, dz in [(0.031, 0.016), (-0.04, 0.039)]:
            small.rod(iron, (x, y + 0.073, z), (x + dx, y + 0.073, z + dz), 0.003, 5)
        for side in [-1, 1]:
            small.ell(steel, x + 0.064 * side, y, z + 0.087, 0.044, 0.045, 0.025, 8)
            small.rod(iron, (x + 0.043 * side, y, z - 0.057), (x + 0.066 * side, y, 0.857), 0.009)
        small.arch(steel, x, y, z + 0.102, 0.043, 0.039, 0.005, 0.006, 12)
    raised_case(cabinets, sill, 0, 0.319, 0.02, 0.807, 0.831, 0.594)
    cabinets.box(trim, 0, 0.326, 0.824, 0.842, 0.642, 0.047)
    for h in [0.226, 0.619]:
        cabinets.box(trim, 0, 0.625, h, 0.812, 0.068, 0.364)
    small.arch(bluepaint, -0.209, 0.668, 0.242, 0.073, 0.064, 0.026, 0.017, 14, pi, tau)
    for s in [-1, 1]:
        cabinets.box(bluepaint, -0.209 + s * 0.086, 0.666, 0.278, 0.024, 0.017, 0.074)
    cabinets.box(gold, 0.209, 0.669, 0.73, 0.242, 0.019, 0.065)
    cabinets.box(rice, -0.25, 0.381, 0.898, 0.213, 0.143, 0.101)
    cabinets.box(corn, -0.25, 0.381, 0.945, 0.223, 0.153, 0.027)
    small.ell(rice, -0.25, 0.381, 0.971, 0.032, 0.011, 0.052, 8)
    # Miniature aralia in a globe-shaped vase.
    small.turn(
        jade,
        0.101,
        0.334,
        [
            (0.844, 0.067),
            (0.895, 0.114),
            (0.951, 0.124),
            (0.989, 0.107),
            (1.083, 0.054),
            (1.12, 0.046),
            (1.14, 0.057),
        ],
        19,
    )
    for i in range(17):
        a = i * 2.4
        r = 0.128 + 0.073 * cos(a * 6)
        h = 0.153 + 0.087 * sin(7 * a)
        x = 0.101 + cos(a) * r
        y = 0.334 + sin(a) * r
        small.rod(forest, (0.101, 0.334, 1.12), (x, y, 1.12 + h), 0.008, 5, 0.001)
        normal = (-0.038 * sin(a), 0.038 * cos(a))
        top = (0.101 + 0.48 * r * cos(a), 0.334 + 0.48 * r * sin(a), 1.174 + 0.59 * h)
        small.add(
            leaf if i % 3 else forest,
            [
                (0.101, 0.334, 1.12),
                (top[0] + normal[0], top[1] + normal[1], top[2] - 0.02),
                top,
                (top[0] - normal[0], top[1] - normal[1], top[2] - 0.02),
                (x, y, 1.12 + h),
            ],
            [(0, 1, 2), (0, 2, 3), (1, 4, 2), (2, 4, 3)],
        )
    for idx in range(4):
        x = 0.549 + 0.076 * (idx % 2)
        y = 0.398 - 0.11 * (idx // 2)
        z = 0.952 + idx * 0.014
        small.turn([corn, rice, jade, petal][idx], x, y, [(0.865, 0.031), (z, 0.031), (z + 0.01, 0.017)], 9)
        small.rod(gold, (x, y, z + 0.01), (x, y, z + 0.033), 0.018)
    cabinets.box(bluepaint, -0.539, 0.313, 0.958, 0.179, 0.039, 0.196)
    cabinets.box(rice, -0.539, 0.342, 0.953, 0.151, 0.013, 0.171)
    # The projecting bullnose of the window sill sits behind the cabinet backs.
    for part in (small, cabinets):
        part.v = [(u, v + 0.061, w) for u, v, w in part.v]
    for side in (-1, 1):
        cabinets.box(teak, side * 0.766, 0.39, 0.014, 0.588, 0.564, 0.028)
    cabinets.box(iron, 0, 0.39, 0.01, 0.788, 0.557, 0.02)
    repeat_room(cabinets, "Nightstands, mini fridge and keepsakes", 0.008)
    repeat_room(small, "Pottery, leaves, twin-bell clocks and lamps")


def desks():
    m = Mesh()
    props = Mesh()
    for s in [-1, 1]:
        x = s * 2.095
        for foot in (2.546, 4.305):
            m.box(teak, x, foot, 0.015, 0.614, 0.055, 0.030)
        m.box(ash, x, 3.423, 0.777, 0.637, 1.814, 0.059)
        m.box(oak, s * 2.376, 3.423, 1.111, 0.063, 1.807, 2.204)
        for y in (2.546, 4.305):
            m.box(cedar, x, y, 0.459, 0.617, 0.054, 0.867)
            m.box(cedar, s * 2.195, y, 1.498, 0.406, 0.052, 1.442)
        m.box(cedar, s * 2.192, 3.42, 2.196, 0.464, 1.815, 0.046)
        m.box(cedar, s * 2.188, 3.42, 1.532, 0.41, 1.816, 0.045)
        m.box(oak, s * 2.205, 3.225, 1.869, 0.357, 0.044, 0.678)
        m.box(cedar, x, 3.342, 0.69, 0.592, 1.424, 0.104)
        for i in range(3):
            m.box(cedar, x, 4.025, 0.157 + 0.224 * i, 0.56, 0.515, 0.214)
            z = 0.157 + 0.224 * i
            props.rod(steel, (s * 1.815, 4.025, z), (s * 1.782, 4.025, z), 0.011, 8, flat_caps=True)
            props.ell(steel, s * 1.782, 4.025, z, 0.026, 0.071, 0.028, 8)
        # Stop the splayed legs at the underside of the seat board. Cut
        # the two back posts against the opposite face of the same board.
        for y in (3.022, 3.477):
            for k in (-1, 1):
                dx = s * (1.444 + 0.214 * k)
                foot = dx + 0.059 * k * s
                props.rod(teak, (dx, y, 0.424), (foot, y, 0.015), 0.028, flat_caps=True, foot_z=0.424)
                props.turn(ink, foot, y, [(0, 0.029), (0.024, 0.028)], 8)
            props.rod(teak, (1.243 * s, y, 0.343), (1.165 * s, y, 0.978), 0.029, flat_caps=True, foot_z=0.476)
        props.rod(teak, (1.171 * s, 3.022, 0.905), (1.171 * s, 3.477, 0.905), 0.026)
        m.box(teak, 1.445 * s, 3.25, 0.45, 0.533, 0.505, 0.052)
        # Books with boards, pages and gold spine rules, memo paper on the cork panel.
        for i, material in enumerate((orchid, iron, celery, petal, corn, bronzed, teak)):
            y = 2.671 + i * 0.06
            h = 0.219 + 0.119 * rng.random()
            m.box(material, 2.21 * s, y, 0.8065 + h / 2, 0.247, 0.057, h)
            m.box(rice, 2.231 * s, y, 0.816 + h / 2, 0.176, 0.043, h)
            m.box(gold, 2.081 * s, y, 0.823 + h * 0.75, 0.007, 0.049, 0.011)
        for i in range(6):
            y = 3.272 + i * 0.109
            z = 1.104 + (0.175 if i % 2 else 0.061)
            m.box((rice, citrus, petal)[i % 3], 2.339 * s, y, z, 0.017, 0.099, 0.123)
            m.box(bronzed, 2.328 * s, y, z + 0.039, 0.008, 0.013, 0.011)
        m.box(corn, 2.236 * s, 2.923, 1.751, 0.228, 0.388, 0.396)
        for i in range(9):
            m.box(ash, 2.21 * s, 3.725, 1.566 + i * 0.024, 0.269, 0.386, 0.014)
        for end in (-1, 1):
            m.box(cedar, 2.198 * s, 3.725 + 0.191 * end, 1.676, 0.253, 0.014, 0.248)
        for i in range(12):
            m.box(bronze, 2.071 * s, 3.547 + i * 0.032, 1.679, 0.016, 0.018, 0.233)
        m.box(rice, 2.213 * s, 3.725, 1.809, 0.312, 0.405, 0.036)
        # Adjustable task light, notebooks, mug and a cup of coloured pencils.
        m.box(steel, 1.999 * s, 3.874, 0.818, 0.268, 0.329, 0.024)
        props.rod(steel, (1.999 * s, 3.874, 0.83), (2.014 * s, 3.866, 1.363), 0.017, flat_caps=True, foot_z=0.83)
        props.rod(steel, (2.014 * s, 3.866, 1.363), (1.989 * s, 3.584, 1.363), 0.012)
        props.turn(
            bluepaint, 1.989 * s, 3.584, [(1.208, 0.143), (1.221, 0.142), (1.33, 0.043), (1.378, 0.032)], 15
        )
        props.turn(night_glow, 1.989 * s, 3.584, [(1.205, 0.121), (1.209, 0.13)], 15)
        props.turn(jade, 2.0 * s, 3.04, [(0.8065, 0.043), (0.922, 0.057)], 12)
        for i in range(10):
            a = i * 2.39
            props.rod(
                (petal, bluepaint, celery, iron)[i % 4],
                (2.0 * s, 3.04, 0.847),
                (2.0 * s + 0.068 * cos(a), 3.04 + 0.063 * sin(a), 1.037 + 0.031 * sin(a * 2)),
                0.006,
                6,
            )
        props.turn(rice, 1.917 * s, 2.855, [(0.8065, 0.053), (0.925, 0.058), (0.925, 0.048), (0.832, 0.048)], 14)
        m.box(bluepaint, 1.972 * s, 3.317, 0.821, 0.255, 0.315, 0.029, 0.156)
        m.box(rice, 1.968 * s, 3.317, 0.841, 0.238, 0.302, 0.027, 0.156)
        # The pen lies in the unused lower margin, parallel to the ruling.
        ends = [(1.968 * s + t * cos(0.156) + 0.131 * sin(0.156),
                 3.317 + t * sin(0.156) - 0.131 * cos(0.156), 0.8615) for t in (-0.09, 0.09)]
        props.rod(iron, *ends, 0.007, 12, flat_caps=True)
    for x, z, w, h in [(-2.223, 1.275, 0.253, 0.297), (-1.854, 1.376, 0.294, 0.219)]:
        m.box(cedar, x, 0.021, z, w, 0.034, h)
        m.box(corn, x, 0.044, z, w - 0.044, 0.025, h - 0.041)
        props.ell(rice, x + 0.022, 0.067, z + 0.046, 0.038, 0.009, 0.039, 10)
        props.polygon(
            jade,
            [(x - w * 0.41, z - h * 0.409), (x + w * 0.405, z - h * 0.409), (x + w * 0.21, z + 0.019)],
            0.067,
            0.007,
        )
    z = 1.93
    m.box(ash, 2.37, 0.369, z, 0.034, 0.243, 0.459)
    m.box(leaf, 2.342, 0.369, z, 0.02, 0.203, 0.421)
    for j in range(6):
        props.ell(rice, 2.316, 0.37 + 0.052 * sin(j), z + 0.061 * cos(j), 0.016, 0.029, 0.038, 8)
    # The outer bedroom has a second window. Keep the side case clear of its stool.
    for part in (m, props):
        part.v = [(u - (0.128 if u > 0 else -0.128) if v > 1.0 else u, v, w) for u, v, w in part.v]
    repeat_room(m, "Maple desks, stationery, books and art", 0.005)
    repeat_room(props, "Chairs, task lights and writing tools")


def twin_detail():
    m = Mesh()
    for s in (-1, 1):
        # Handwritten index cards, lined notebook and gilded page edges.
        for j in range(6):
            y = 3.272 + j * 0.109
            z = 1.104 + (0.175 if j % 2 else 0.061)
            for i in range(4):
                m.box(ink, s * 2.328, y - 0.008 * i, z + 0.012 - 0.014 * i, 0.002, 0.068 - 0.011 * i, 0.002)
        for j in range(7):
            y = 2.671 + j * 0.06
            for z in (0.876, 0.888, 0.954):
                m.box(gold, s * 2.081, y, z, 0.006, 0.038, 0.005)
            m.box(flax, s * 2.081, y, 0.926, 0.007, 0.038, 0.029)
        for j in range(11):
            off = 0.021 * (j - 5)
            m.box(
                sill, 1.968 * s - off * sin(0.156), 3.317 + off * cos(0.156), 0.855, 0.207, 0.0018, 0.0005, 0.156
            )
        for j in range(6):
            m.box(bluepaint, s * 1.953, 3.227 + j * 0.021, 0.856, 0.126 + 0.021 * sin(j), 0.0024, 0.0006, 0.156)
        m.box(petal, s * 1.974, 3.421, 0.856, 0.144, 0.016, 0.0007, 0.156)
        for j in range(10):
            a = j * 2.39
            x, y, z = 2.0 * s + 0.068 * cos(a), 3.04 + 0.063 * sin(a), 1.037 + 0.031 * sin(a * 2)
            m.rod(ash, (x, y, z), (x + 0.006 * cos(a), y + 0.006 * sin(a), z + 0.015), 0.006, 6, 0.001)
        m.turn(teak, 1.917 * s, 2.855, [(0.904, 0.047), (0.909, 0.047)], 12)
        m.arch(rice, 1.912 * s, 2.855, 0.867, 0.073, 0.028, 0.007, 0.007, 10, -pi * 0.5, pi * 0.5)
        # Woven document tray and a paper shopping bag with cord handles.
        m.box(citrus if s < 0 else petal, s * 2.028, 2.878, 1.732, 0.172, 0.281, 0.355)
        m.box(orchid, s * 2.028, 2.878, 1.911, 0.148, 0.263, 0.007)
        for k in (-1, 1):
            a = Mesh()
            a.arch(ink, 0, 0, 0, 0.067, 0.103, 0.009, 0.014, 15)
            join(m, a, s * 2.031 + k * 0.053, 2.878, 1.902, pi / 2)
        for k in range(5):
            m.box(rice, s * 1.942, 2.892 + 0.042 * (k - 2), 1.722, 0.011, 0.014, 0.281)
        for k in range(2):
            y = 2.559 + 0.109 * k
            m.box((citrus, rice)[k], s * 1.944, y, 1.445 - k * 0.036, 0.012, 0.092, 0.133)
            m.rod(steel, (s * 1.935, y, 1.482 - k * 0.036), (s * 1.974, y, 1.482 - k * 0.036), 0.01, 7)
        for k in (-1, 1):
            m.rod(steel, (s * 1.239, 3.251 + 0.218 * k, 0.842), (s * 1.175, 3.251 + 0.218 * k, 0.842), 0.014, 8)
        for j in (-1, 1):
            m.rod(oak, (s * (1.443 + 0.222 * j), 3.05, 0.263), (s * (1.443 + 0.222 * j), 3.456, 0.263), 0.014, 7)
        # Bed drawers and stitched hem.
        for k in range(3):
            m.box(cedar, s * 1.72, 1.21 + (k - 1) * 0.676, 0.224, 1.05, 0.641, 0.232)
            m.box(oak, s * 1.181, 1.21 + (k - 1) * 0.676, 0.224, 0.047, 0.615, 0.224)
            m.box(iron, s * 1.156, 1.21 + (k - 1) * 0.676, 0.239, 0.024, 0.15, 0.017)
        for j in range(19):
            m.box(linen, s * 1.725 + (j - 9) * 0.054, 2.328, 0.477 + 0.012 * cos(j * 2), 0.011, 0.039, 0.014)
    # Over-ear headphones hung from the inner face of the study alcove.
    m.arch(ink, 2.013, 4.058, 1.026, 0.096, 0.164, 0.016, 0.028, 20)
    for sign in (-1, 1):
        m.rod(ink, (2.013 + sign * 0.063, 4.058, 1.01), (2.013 + sign * 0.12, 4.058, 1.01), 0.063, 14)
        m.rod(steel, (2.013 + sign * 0.119, 4.058, 1.01), (2.013 + sign * 0.127, 4.058, 1.01), 0.045, 14)
    m.rod(steel, (2.013, 4.009, 1.187), (2.013, 4.292, 1.187), 0.009, 10)
    m.v = [(u - (0.128 if u > 0 else -0.128) if v > 2.42 else u, v, w) for u, v, w in m.v]
    repeat_room(m, "Twin   /   headphones, index cards and woven baskets", 0.001)
    rear = Form()
    for s in (-1, 1):
        wardrobe(rear, s * 1.623, 5.355)
    rear.v = [
        (1.516 * (1 if u > 0 else -1) + (u - 1.623 * (1 if u > 0 else -1)) * 0.883, 5.249 + (v - 5.355) * 0.86, w)
        for u, v, w in rear.v
    ]
    repeat_room(rear, "Twin   /   entrance storage", 0.005)
