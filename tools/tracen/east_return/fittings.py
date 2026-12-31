"""Room origins, finishes, upholstery, curtains and shared desk fittings."""

from math import cos, pi, sin, tau
from random import Random

from craft import Mesh, bronze, collection, glazing, gold, ivory, lamp, mat, teak, trim
from mathutils import Vector
from teaching.rooms import grille, linen, paper

trainer = collection('East return   /   Trainer office')
council = collection('East return   /   Student council')


rng = Random(5386)
rose = mat('Council • burgundy velvet', 'a44056', 0.68, grain=55, other='ad536a', bump=0.0009)
silk = mat('Council • dark folds', '762b43', 0.51)
frame = mat('Council • cherrywood', '673634', 0.41, grain=4.0, other='452622', bump=0.002)
carve = mat('Council • mahogany', '864937', 0.38, grain=12.0, other='5a352a', bump=0.003)
binding = mat('Council • gilt fringe', 'efbe72', 0.47, 0.17)
coral = mat('Council • peach linen', 'ff995f', 0.74)
orchid = mat('Council • lilac linen', 'ebe5ff', 0.72)
indigo = mat('Trainer • canvas', '465e93', 0.67)
sky = mat('Trainer • curtain folds', 'bfdaed', 0.81)
screen = mat('Trainer • slate graphite', '434859', 0.37, 0.38)
leaf = [mat('Ficus • leaf ' + str(i), c, 0.49) for i, c in enumerate(['315731', '5e8d36', '467a40', '719948'])]
marks = [
    mat('Trainer • marker ' + str(i), c, 0.71)
    for i, c in enumerate(['4166ba', 'ef575a', 'dfaa42', '497da0', 'fb98a4', '59a297'])
]
walnut = mat('Trainer • waxed panel', '744432', 0.51, grain=5, other='874e37', bump=0.0017)
rug = mat('Council • woven wool', 'd1b580', 0.78, grain=109, other='fff1cd', bump=0.01)
border = mat('Council • rug border', '83532b', 0.78)
pen = mat('Trainer • nib', '191e2b', 0.29)
spruce = mat('Trainer • pinboard', '315345', 0.89)


def finish_wood(name, low, high, across=False):
    # Stretch the fibres along the rails and in the direction of the stiles.
    m = mat(name, low, 0.34, grain=3.4, other=high, bump=0.00045)
    nodes = m.node_tree.nodes
    bsdf = nodes.get('Principled BSDF')
    bsdf.inputs['Coat Weight'].default_value = 0.215
    bsdf.inputs['Coat Roughness'].default_value = 0.25
    scale = nodes.new('ShaderNodeVectorMath')
    scale.location = (-1030, 360)
    scale.operation = 'MULTIPLY'
    scale.inputs[1].default_value = (13, 13, 1.4) if across else (1.14, 8.4, 17)
    wire = m.node_tree.links.new
    wire(next(n for n in nodes if n.type == 'TEX_COORD').outputs['Object'], scale.inputs[0])
    wire(scale.outputs[0], next(n for n in nodes if n.type == 'TEX_NOISE').inputs['Vector'])
    return m


figured = finish_wood('Council • quartered cherry', '351d20', '884735')
stile = finish_wood('Council • satin finish stiles', '351d1e', '733931', True)
maple = finish_wood('Trainer • polished maple', 'a56134', 'e7b772')
cord = mat('Council • raised piping', 'c07c74', 0.48)
hide = mat('Council • book leather', '26413a', 0.39, grain=72, other='2e5142', bump=0.0004)
baize = mat('Council • damask', '85304c', 0.71, grain=129, other='a55267', bump=0.00045)
chrome = mat('Fittings • brushed nickel', 'b0bcc6', 0.28, 0.76)
soft = mat('Fittings • rubber', '252c35', 0.78)
wire_blue = mat('Trainer • upholstery piping', '8eabcb', 0.48)
glazed = glazing('Cabinet • reflection', '8cbae1', 0.858)
ink = mat('Trainer • aluminium frames', '596b81', 0.41, 0.46)
for velvet in (rose, baize, coral, orchid, indigo):
    shader = velvet.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Sheen Weight'].default_value = 0.36
    shader.inputs['Sheen Tint'].default_value = velvet.diffuse_color


def piping(g, finish, path, r=0.004, n=7):
    """Continuous profile along bent tube frames, welting or metalwork."""
    path = [Vector(p) for p in path]
    verts = []
    for i, p in enumerate(path):
        tangent = (path[min(i + 1, len(path) - 1)] - path[max(0, i - 1)]).normalized()
        if not i:
            normal = tangent.orthogonal().normalized()
        lateral = tangent.cross(normal).normalized()
        normal = lateral.cross(tangent)
        for j in range(n):
            a = tau * j / n
            verts.append(p + r * (normal * cos(a) + lateral * sin(a)))
    faces = [
        (k + j, k + (j + 1) % n, k + n + (j + 1) % n, k + n + j)
        for k in range(0, len(verts) - n, n)
        for j in range(n)
    ]
    faces.extend([tuple(reversed(range(n))), tuple(range(len(verts) - n, len(verts)))])
    g.add(finish, verts, faces, True)


def pad(g, m, center, size, welt, vertical=False, pillow=False):
    """Loft the cloth around a rounded seat or pillow, with a turned edge seam."""
    sx, sy, sz = (v / 2 for v in size)
    count = 48
    verts = []

    def power(x):
        a = 0.285 if pillow else 0.224
        return (abs(x) ** a) * (1 if x >= 0 else -1)

    for j in range(17):
        h = pi * (j - 8) / 16.13
        for i in range(count):
            u = power(cos(tau * i / count))
            v = power(sin(tau * i / count))
            if pillow:
                # Pinch the fabric in along each edge, leaving high, full corners.
                bulge = sin(h)
                xx = u * (1 - 0.112 * (1 - v * v)) * cos(h) ** 0.83
                yy = v * (1 - 0.107 * (1 - u * u)) * cos(h) ** 0.83
                zz = bulge * (1 - 0.29 * (xx * yy) ** 2) + 0.09 * sin(12 * v + u) * cos(h) ** 4
            else:
                xx, yy, zz = u * cos(h) ** 0.36, v * cos(h) ** 0.36, power(sin(h))
            offset = (sz * zz, sx * xx, sy * yy) if vertical else (sx * xx, sy * yy, sz * zz)
            verts.append(tuple(a + b for a, b in zip(center, offset)))
    faces = [
        (k + i, k + (i + 1) % count, k + count + (i + 1) % count, k + count + i)
        for k in range(0, len(verts) - count, count)
        for i in range(count)
    ]
    faces.extend([tuple(reversed(range(count))), tuple(range(len(verts) - count, len(verts)))])
    g.add(m, verts, faces, True)
    seam = verts[8 * count : 9 * count]
    piping(g, welt, seam + [seam[0]], 0.0045 if pillow else 0.0035)


def report(g, x, y, z):
    """A4 meeting sheet with a ruled matrix, marked intervals and time series."""
    g.box(hide, x, y, z + 0.006, 0.232, 0.32, 0.012)
    g.box(paper, x, y, z + 0.014, 0.21, 0.297, 0.006)

    def mark(c, x0, y0, w, d):
        g.box(c, x + x0, y + y0, z + 0.0177, w, d, 0.0006)

    mark(indigo, -0.035, 0.122, 0.108, 0.012)
    mark(marks[2], 0.063, 0.122, 0.05, 0.012)
    for j in range(7):
        mark(grille, 0, 0.092 - j * 0.014, 0.174, 0.001)
        if j < 6:
            for i in range(4):
                mark(
                    marks[(i + j) % 6] if i == 0 else ink,
                    -0.068 + i * 0.043,
                    0.085 - j * 0.014,
                    0.026 - 0.002 * ((i + j) % 4),
                    0.0036,
                )
    for j in range(17):
        h = 0.025 + 0.032 * j / 17 + 0.016 * sin(1.75 * j)
        mark(marks[0] if j % 4 else marks[1], (j - 8) * 0.0098, h * 0.5 - 0.095, 0.0074, h)
    mark(grille, -0.022, -0.116, 0.133, 0.003)
    mark(grille, -0.039, -0.126, 0.099, 0.003)
    g.box(gold, x, y + 0.144, z + 0.021, 0.065, 0.007, 0.009)


def cup(g, x, y, z):
    for finish, profile in [
        (trim, [(0, 0.033), (0.005, 0.069), (0.011, 0.082), (0.013, 0.081), (0.007, 0.048)]),
        (
            trim,
            [
                (0.008, 0.026),
                (0.014, 0.036),
                (0.041, 0.046),
                (0.08, 0.052),
                (0.079, 0.048),
                (0.048, 0.041),
                (0.024, 0.03),
            ],
        ),
        (teak, [(0.069, 0.047), (0.071, 0.047)]),
    ]:
        g.turn(finish, x, y, [(z + h, r) for h, r in profile])
    for r, h in [(0.0515, 0.075), (0.079, 0.0125)]:
        piping(g, gold, [(x + r * cos(tau * i / 40), y + r * sin(tau * i / 40), z + h) for i in range(41)], 0.0013)
    g.arch(trim, x + 0.049, y, z + 0.045, 0.02, 0.019, 0.006, 0.008, 12, -0.58 * pi, 0.58 * pi)


def point(room, x, y, z):
    if room == trainer:
        return (x, y, z + 0.12)
    return (49.39 - y, 99 + x, z + 4.67)


def attach(g, room, name, x=0, y=0, z=0, turn=0, r=0.005):
    return g.finish(name, room, point(room, x, y, z), turn + (pi / 2 if room == council else 0), bevel=r)


def glow(room, x, y, z, watts, diameter):
    lamp(
        'Office • pendant pool',
        room,
        point(room, x, y, z),
        watts,
        watts * 1.28,
        (1, 0.865, 0.683),
        diameter,
        'AREA',
    )


def potted(room, x, y, h):
    g = Mesh()
    g.turn(
        ivory, 0, 0, [(0, 0.173), (0.024, 0.209), (0.056, 0.206), (0.382, 0.256), (0.406, 0.267), (0.431, 0.261)]
    )
    g.turn(teak, 0, 0, [(0.431, 0.243), (0.435, 0.243)])
    g.turn(bronze, 0, 0, [(0.044, 0.206), (0.053, 0.209)])
    for i in range(31 if room == council else 17):
        a = i * 2.4
        b = i / (31 if room == council else 17)
        z = 0.49 + (h - 0.46) * b * 0.78
        spread = rng.uniform(0.29, 0.53) * (1.32 - b * 0.66)
        height = 0.18 + (h - z) * rng.uniform(0.12, 0.27)
        g.rod(leaf[0], (0, 0, 0.392), (0.15 * cos(a), 0.15 * sin(a), z), 0.012, 6)
        pts = []
        for j in range(9):
            f = j / 8
            w = sin(pi * f) ** 0.77 * 0.082 + 0.002
            for m in (-1, 0, 1):
                r = 0.15 + spread * f
                pts.append(
                    (
                        r * cos(a) - m * w * sin(a),
                        r * sin(a) + m * w * cos(a),
                        z + height * sin(f * 2.16) + abs(m) * w * 0.51,
                    )
                )
        g.add(rng.choice(leaf), pts, [(i, i + 3, i + 4, i + 1) for i in range(24) if i % 3 != 2], True)
    attach(g, room, 'Ficus   /   glazed stoneware', x, y, r=0)


def curtains(room, cx, cy, half, lo, hi, cloth, angle):
    g = Mesh()
    g.rod(teak, (-half - 0.18, 0, hi + 0.046), (half + 0.18, 0, hi + 0.046), 0.039)
    for s in (-1, 1):
        outer = half + 0.16
        pts = []
        for j in range(23):
            t = j / 22
            width = (0.241 + 0.196 * abs(t - 0.41) + 0.66 * max(0, t - 0.41) ** 1.09) * (
                1.91 if room == council else 1.0
            )
            for i in range(37):
                u = i / 36
                x = s * (outer - u * width + 0.083 * cos(5 * t))
                y = -0.062 - 0.085 * sin(8 * pi * u) - 0.075 * t * t
                pts.append((x, y, lo + t * (hi - lo) + 0.033 * cos(8 * pi * u) * (1 - t)))
        faces = [
            (37 * j + i, 37 * j + i + 1, 37 * j + i + 38, 37 * j + i + 37) for j in range(22) for i in range(36)
        ]
        g.add(cloth, pts, faces, True)
        g.box(
            binding if room == council else linen,
            s * (outer - 0.18),
            -0.197,
            lo + 0.41 * (hi - lo),
            0.55 if room == council else 0.371,
            0.096,
            0.082,
        )
    attach(g, room, 'Drapery   /   gathered voile', cx, cy, turn=angle, r=0)
