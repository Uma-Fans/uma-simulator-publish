"""Teaching floors. Local modules retain common floor, window and door datums."""

from math import cos, hypot, pi, sin
from random import Random

import bpy
from craft import (
    Mesh,
    bronze,
    collection,
    glass,
    gold,
    instance,
    iron,
    ivory,
    lamp,
    lime,
    mat,
    oak,
    sage,
    teak,
    trim,
)
from joinery import veneer
from library_furniture.decor import pier_axis
from teaching import classwork, reading_room, teaching_wall, windows
from teaching.school import fanwall, floor, school, step

upper = collection("04   /   Reception, stairs and long galleries", school)
classes = collection("05   /   Form rooms and seminar tables", school)
library = collection("06   /   Reading rooms and stacks", school)
fixtures = collection("07   /   Pendant lights", school)
batches = [
    ("875328", "c7894b", "efc486"),
    ("9f6935", "d59b59", "f6d29e"),
    ("936337", "d69a60", "f3c784"),
    ("844722", "bd7c46", "e5b674"),
    ("92623c", "c9955a", "e1ba80"),
    ("905a30", "c48746", "edb876"),
    ("915735", "cb8a52", "f5c48b"),
]
parquet, crossgrain = [
    [veneer("Parquet • " + str(j) + " " + str(i), j, c, 0.44, 0.85) for i, c in enumerate(batches)]
    for j in range(2)
]
steel = mat("Equipment • dove grey", "aab6c7", 0.37, 0.22)
blonde = mat("Maple • school desks", "e6ae65", 0.35, grain=6, other="f5d59c", bump=0.001)
blackboard = mat("Chalkboard • dark green", "254e43", 0.79, grain=3, other="447765", bump=0.002)
grille = mat("Enamel • blue grey", "95afbe", 0.36)
linen = mat("Curtain • sky cotton", "dfefff", 0.81)
paper = mat("Books • pages", "f8f2dc", 0.76)
velvet = mat("Upholstery • fern", "297655", 0.8)
books = [
    mat("Library • cloth " + str(i), c, 0.59)
    for i, c in enumerate(
        ["3f6350", "b55537", "f4d892", "6383af", "c0905b", "b8c88e", "a8d4da", "395376", "8a3941"]
    )
]
lit = mat("Pendants • opal", "fff2cf", 0.36, glow=2.9, night=7)
opal = mat("Class • opal shade", "fffae9", 0.4, glow=2.1, night=0)
shadeglass = mat("Stair lights • diffuse", "ffefbd", 0.28, glow=1.15, night=0.36)
rng = Random(694)


def text(coll, label, loc, rot, size, m, depth=0.002):
    data = bpy.data.curves.new("School lettering", "FONT")
    data.body = label
    data.size = size
    data.extrude = depth
    data.align_x = "CENTER"
    data.align_y = "CENTER"
    ob = bpy.data.objects.new("Lettering   /   " + label, data)
    coll.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = (pi / 2, 0, rot)
    data.materials.append(m)
    return ob


def woven_floor(g, x1, x2, y1, y2, z, *, bedded=False):
    # Basket weave, four quarter-sawn fillets per square.
    nx, ny = round((x2 - x1) / 0.62), round((y2 - y1) / 0.62)
    w, d = (x2 - x1) / nx, (y2 - y1) / ny
    for i in range(nx):
        for j in range(ny):
            for k in range(4):
                a = (i + j) % 2
                x = x1 + w * (i + ((k + 0.5) / 4 if a else 0.5))
                y = y1 + d * (j + (0.5 if a else (k + 0.5) / 4))
                mat = rng.choice(crossgrain if a else parquet)
                width = w / (4 if a else 1) - 0.0019
                depth = d / (1 if a else 4) - 0.0019
                # On a continuous bed the bottom is 20 mm inside solid wood.
                g.box(mat, x, y, z - 0.011, width, depth, 0.022, caps=(not bedded, True))


def layers():
    g = Mesh()
    for x1, x2, y1, y2 in [
        (-6.4, 6.4, 114.72, 121.5),
        (-18.4, -6.4, 114, 121.5),
        (6.4, 18.4, 114, 121.5),
        (-36.4, -18.4, 116, 121.5),
        (18.4, 36.4, 116, 121.5),
        (-36.4, -2.73, 121.5, 127.5),
        (2.73, 36.4, 121.5, 127.5),
        (-36.4, 36.4, 127.5, 134),
        (-6.4, 6.4, 134, 158),
    ]:
        woven_floor(g, x1, x2, y1, y2, 0, bedded=True)
        # Fill 1.9 mm plank joints up to 2 mm below the walking surface.
        g.slab(teak, x1, x2, y1, y2, -0.067, -0.002)
        g.slab(lime, x1, x2, y1, y2, -0.245, -0.064)
    g.finish("Parquet   /   first landing and teaching floor", upper, (0, 0, floor))
    # Mesh instances share every plank.
    for k in [1, 2]:
        instance(upper.objects[0], "Teaching deck   /   level " + str(k + 1), (0, 0, floor + k * step))
    g = Mesh()
    g.slab(oak, -2.73, 2.73, 121.5, 127.5, -0.016, floor)
    for k in range(3):
        z = floor + k * step
        # Battens pick up the exterior pier positions.
        for s in [-1, 1]:
            for i in range(6):
                x = (6.4 + 6 * i) * s
                y = 114.39 if i < 2 else 116.41
                g.box(teak, x, y, z + 2.136, 0.19, 0.23, 4.28)
                g.box(teak, x, y, z + 0.184, 0.36, 0.34, 0.37)
                g.box(teak, x, 121.25, z + 2.136, 0.271, 0.235, 4.28)
                g.box(teak, x, 121.22, z + 0.184, 0.36, 0.34, 0.37)
                g.box(teak, x, 121.28, z + 3.976, 0.433, 0.29, 0.47)
            for x1, x2, y0 in [(6.4, 18.4, 114.39), (18.4, 36.4, 116.39)]:
                for t in [0, 1]:
                    g.box(
                        teak, s * (x1 + x2) / 2, y0 + t * 0.11, z + 4.167 + t * 0.096, x2 - x1, 0.18, 0.103
                    )
                for h, m in [(0.35, sage), (0.131, teak)]:
                    g.box(m, s * (x1 + x2) / 2, y0, z + h / 2, x2 - x1, 0.062 if m == sage else 0.081, h)
                g.box(teak, s * (x1 + x2) / 2, y0, z + 0.373, x2 - x1, 0.112, 0.061)
        for y in [121.11, 121.21]:
            g.box(teak, 0, y, z + 4.204, 72.2, 0.104, 0.154)
    g.slab(lime, -36.32, 36.32, 116.28, 133.8, 13.43, 13.68)
    g.slab(lime, -18.34, 18.34, 114.12, 116.29, 13.43, 13.68)
    g.slab(lime, -6.32, 6.32, 133.79, 157.81, 13.43, 13.68)
    for k in [1, 2]:
        g.slab(parquet[2], -6.19, 6.19, 112.39, 114.72, floor + k * step - 0.242, floor + k * step)
    g.finish("Thresholds   /   galleries, cornices and ceiling planes", upper)
    for h, ymin, start, count in [(4.835, 116.39, 18.4, 3), (6.835, 114.39, 6.4, 2)]:
        g = Mesh()
        r = h / 2
        fanwall(g, 0, 3.159, r, 0.837, 4.297, lime, 0.0, 0.237)
        g.arch(teak, 0, 0, 3.156, r, 0.837, 0.093, 0.351)
        for s in [-1, 1]:
            g.box(teak, s * (r - 0.062), 0, 1.638, 0.14, 0.31, 3.276)
            g.box(oak, s * (r - 0.121), 0, 1.638, 0.064, 0.347, 3.276)
        p = None
        for side in [-1, 1]:
            for k in range(3):
                for i in range(count):
                    pos = (side * (start + i * 6), ymin + r, floor + k * step)
                    if p is None:
                        p = g.finish("Gallery   /   arched transverse beam", upper, pos, pi / 2, 0.009)
                    else:
                        instance(p, "Gallery   /   arched transverse beam", pos, pi / 2)


def returning_rail(g, material, radius, h):
    """Sweep a continuous rail from the foot of one flight to the head of the next."""
    turn = 0.19
    pitch = step / (2 * 4.475)
    sides = 12
    points = []

    def ring(a, run):
        # The two tangents have the same upward pitch. A short eased hump
        # either side of the crown brings both ends to exactly the same level.
        slope = pitch * cos(2 * a)
        norm = hypot(1, slope)
        z = h + step / 2 + turn * pitch * sin(a) * cos(a) - run * pitch * cos(a)
        for j in range(sides):
            u = turn - radius * cos(j * pi / 6)
            v = -radius * sin(j * pi / 6) / norm
            points.append((
                -u * cos(a) - v * slope * sin(a),
                125.945 - run + u * sin(a) - v * slope * cos(a),
                z + v,
            ))

    ring(0, 4.475)
    for i in range(33):
        ring(i * pi / 32, 0)
    ring(pi, 4.475)
    faces = []
    for start in range(0, len(points) - sides, sides):
        for j in range(sides):
            a, b = start + j, start + (j + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    # Only the two exposed ends need caps.
    faces.extend([tuple(reversed(range(sides))), tuple(range(len(points) - sides, len(points)))])
    g.add(material, points, faces, True, flat_caps=True)


def stairs():
    g = Mesh()
    # Two flights of 13 risers per storey, with the second returning over the foyer.
    for k in range(2):
        f = floor + k * step
        for flight in range(2):
            d = 1 if flight == 0 else -1
            x = -1.348 * d
            z = f + flight * step / 2
            for i in range(13):
                top = z + (i + 1) * 0.175
                y = 121.5 + (i + 0.5) * 0.34 if d == 1 else 125.92 - (i + 0.5) * 0.34
                g.box(oak, x, y, top - 0.171, 2.561, 0.349, 0.322)
                # The lower flight starts at Y=121.4625 for the planted
                # sole. Only the return needs the shorter 35 mm projection
                # to release the capsule before the descending snap.
                depth = 0.382 if flight else 0.387
                g.box(parquet[3], x, y - d * 0.014, top - 0.025, 2.61, depth, 0.05)
                g.box(gold, x, y - d * 0.175, top - 0.018, 2.577, 0.015, 0.028)
                for edge in (-1.158, 1.158):
                    if i % 3 == 0:
                        g.box(teak, x + edge, y, top + 0.431, 0.118, 0.128, 0.887)
                        g.box(oak, x + edge, y, top + 0.851, 0.162, 0.172, 0.137)
                    for of in (-0.086, 0.084):
                        g.box(teak, x + edge, y + of, top + 0.418, 0.042, 0.051, 0.872)
            for edge in (-1.158, 1.158):
                y0 = 121.47 if d == 1 else 125.945
                y1 = 125.945 if d == 1 else 121.47
                for adj, r, m in [(1.0, 0.076, teak), (1.049, 0.032, oak), (0.165, 0.048, oak)]:
                    if d * edge > 0 and adj >= 1:
                        if flight == 0:
                            returning_rail(g, m, r, f + adj)
                    else:
                        g.rod(m, (x + edge, y0, z + adj), (x + edge, y1, z + step / 2 + adj), r, 12)
        g.slab(oak, -2.714, 2.714, 125.92, 127.51, f + 2.04, f + 2.275)
        # Continue the backing past the last lights to guard the top gallery.
        top = f + step
        g.slab(lime, -2.72, 2.72, 127.36, 127.53, f, top + (0.96 if k == 1 else 0))
        for x in [-1.67, 0, 1.67]:
            g.box(shadeglass, x, 127.303, f + 3.852, 1.207, 0.084, 2.28)
            for i in range(-2, 3):
                g.box(teak, x + i * 0.309, 127.232, f + 3.86, 0.035, 0.086, 2.394)
            for i in range(7):
                g.box(teak, x, 127.232, f + 2.72 + i * 0.38, 1.27, 0.087, 0.042)
        for side in [-1, 1]:
            g.box(lime, side * 2.762, 124.44, f + 2.24, 0.149, 5.873, 4.66)
            g.box(teak, side * 2.754, 121.522, f + 2.24, 0.235, 0.25, 4.62)
    # Match the gallery dado, leaving the view across the stairwell open.
    gallery = floor + 2 * step
    g.box(sage, 0, 127.545, gallery + 0.48, 5.39, 0.037, 0.94)
    g.box(teak, 0, 127.565, gallery + 0.072, 5.39, 0.063, 0.144)
    for i in range(-3, 4):
        g.box(teak, i * 0.878, 127.567, gallery + 0.54, 0.056, 0.044, 0.795)
    g.box(teak, 0, 127.453, gallery + 0.946, 5.41, 0.283, 0.078)
    g.box(oak, 0, 127.453, gallery + 1.006, 5.41, 0.297, 0.046)
    for side in [-1, 1]:
        for x in [3.24, 5.71]:
            g.box(teak, x * side, 121.42, 6.79, 0.298, 0.32, 13.37)
            for k in range(3):
                g.box(oak, x * side, 121.42, k * step + 0.38, 0.441, 0.44, 0.66)
    for k in range(3):
        for side in [-1, 1]:
            g.box(velvet, side * 4.41, 127.6, floor + k * step + 0.01, 2.11, 12, 0.02)
            for r in [-1, 1]:
                g.box(gold, side * 4.41 + r * 0.96, 127.6, floor + k * step + 0.021, 0.029, 12, 0.003)
    for s in [-1, 1]:
        g.box(lime, s * 2.762, 124.44, 11.31, 0.149, 5.873, 4.31)
        g.box(teak, s * 2.715, 124.44, 10.17, 0.23, 5.873, 0.099)
    for i in range(15):
        x = -2.674 + i * 0.185
        g.box(teak, x, 121.504, 9.71, 0.058, 0.066, 1.099)
        # Brass sockets turn back against the post at both ends of the guard.
        for z, direction in ((gallery, 1), (10.194, -1)):
            profile = ((0, 0.046), (0.017, 0.046), (0.025, 0.037), (0.052, 0.037), (0.059, 0.029))
            rings = profile[::direction]
            points = [
                (x + u * r, 121.504 + v * (r + 0.004), z + direction * h)
                for h, r in rings for u, v in ((1, 1), (-1, 1), (-1, -1), (1, -1))
            ]
            g.add(gold, points, [
                (k + i, k + (i + 1) % 4, k + (i + 1) % 4 + 4, k + i + 4)
                for k in range(0, len(points) - 4, 4) for i in range(4)
            ])
    g.box(oak, -1.38, 121.504, 10.252, 2.76, 0.129, 0.116)
    g.finish("Dogleg stair   /   maple treads and turned rails", upper, bevel=0.009)


def pendant(x, y, z, style, watts):
    g = Mesh()
    h = 0.694 if style == "room" else 0.774
    g.turn(iron, 0, 0, [(0, 0.015), (h, 0.015), (h + 0.05, 0.094), (h + 0.085, 0.091)])
    if style == "room":
        g.turn(
            steel,
            0,
            0,
            [
                (-0.227, 0.325),
                (-0.211, 0.321),
                (-0.19, 0.31),
                (-0.158, 0.278),
                (-0.023, 0.087),
                (-0.003, 0.069),
                (0.024, 0.065),
                (0.105, 0.055),
            ],
            48,
            flat_caps=True, caps=(False, True),
        )
        g.turn(
            trim,
            0,
            0,
            [(-0.243, 0.314), (-0.245, 0.317), (-0.244, 0.324), (-0.24, 0.329),
             (-0.234, 0.33), (-0.227, 0.325)],
            48,
            caps=(False, False),
        )
        g.turn(iron, 0, 0, [(0.079, 0.06), (0.104, 0.059), (0.126, 0.034), (0.155, 0.033), (0.158, 0.026)])
        g.turn(steel, 0, 0, [(0.118, 0.048), (0.132, 0.041), (0.142, 0.034)])
        g.turn(
            steel,
            0,
            0,
            [
                (h + 0.023, 0.053),
                (h + 0.04, 0.103),
                (h + 0.05, 0.105),
                (h + 0.06, 0.133),
                (h + 0.064, 0.135),
            ],
        )
        for i in range(4):
            g.ell(bronze, 0.318 * cos(i * pi / 2), 0.318 * sin(i * pi / 2), -0.211, 0.006, 0.006, 0.006, 8)
        g.turn(
            opal,
            0,
            0,
            [(-0.258, 0.21), (-0.254, 0.277), (-0.248, 0.301), (-0.243, 0.314)],
            48,
            caps=(True, False),
        )
    else:
        for i in range(4):
            g.rod(bronze, (0, 0, 0.044), (0.374 * cos(pi * i / 2), 0.374 * sin(pi * i / 2), -0.422), 0.011)
        g.turn(teak, 0, 0, [(-0.456, 0.379), (-0.399, 0.417), (-0.36, 0.412)])
        g.turn(lit, 0, 0, [(-0.611, 0.045), (-0.598, 0.132), (-0.539, 0.271), (-0.444, 0.38)])
    pos = (x, y, z + 4.245 - h)
    if style in hangs:
        instance(hangs[style], "Pendant   /   " + style, pos)
    else:
        hangs[style] = g.finish("Pendant   /   " + style, fixtures, pos)
    pool = lamp(
        "Pendant pool",
        fixtures,
        (x, y, pos[2] - (0.28 if style == "room" else 0.64)),
        watts,
        4.7 if style == "room" else watts * 0.83,
        (0.89, 0.945, 1) if style == "room" else (1.0, 0.956, 0.896),
        1.31,
        "AREA",
    )
    if style == "room":
        pool["classroom_fill"] = True


hangs = {}


def doorwall():
    g = Mesh()
    for a, b in [(-6, -4.76), (-3, 6)]:
        w = b - a
        g.slab(lime, a, b, -0.099, 0.099, 0, 4.29)
        for z, h, m, d in [
            (0.47, 0.94, sage, 0.223),
            (0.1, 0.2, teak, 0.291),
            (0.97, 0.091, teak, 0.286),
            (3.03, 0.096, teak, 0.268),
            (3.71, 0.085, teak, 0.263),
        ]:
            g.box(m, (a + b) / 2, 0, z + 0.001, w - 0.002, d, h)
    for x in [-4.76, -3.02]:
        g.box(teak, x, 0, 1.619, 0.14, 0.318, 3.21)
    g.box(teak, -3.873, 0, 2.816, 1.798, 0.311, 0.147)
    g.box(lime, -3.873, 0, 4.008, 1.782, 0.192, 0.586)
    for x in [-3.876, -2, -0.24, 1.52, 3.28, 5.04]:
        g.box(grille, x, 0, 3.36, 1.681, 0.214, 0.618)
        for i in range(3):
            g.box(teak, x - 0.844 + i * 0.844, 0, 3.36, 0.066, 0.25, 0.62)
    for ofs in [-1, 1]:
        x = -3.873 + ofs * 1.246
        g.box(grille, x, -0.161, 1.374, 0.878, 0.087, 2.7)
        g.box(glass, x, -0.214, 1.738, 0.546, 0.019, 1.33)
        g.box(iron, x - ofs * 0.317, -0.226, 1.247, 0.037, 0.025, 0.324)
    g.box(teak, -5.3, -0.522, 3.04, 0.076, 0.935, 0.346)
    g.box(lit, -5.3, -0.543, 3.04, 0.086, 0.832, 0.293)
    return g


def reading():
    for k in range(3):
        z = floor + k * step
        for i in range(3):
            reading_room.case(library, (i * 2.39 - 2.39, 157.13, z), 0, k * 3 + i)
        for i in range(7):
            for sign in [-1, 1]:
                reading_room.case(
                    library,
                    (sign * 5.445, 136.8 + i * 2.79, z),
                    -sign * pi / 2,
                    12 * k + 2 * i + (sign > 0),
                )
        for j, y in enumerate([145.33, 149.82, 154.31]):
            for sign in [-1, 1]:
                variant = 12 * k + 4 * j + (sign > 0) * 2
                reading_room.case(library, (sign * 2.329, y, z), 0, variant)
                reading_room.case(library, (sign * 2.329, y + 0.304, z), pi, variant + 1)
        for x in [-2.26, 2.26]:
            for y in [136.174, 140.741]:
                reading_room.table(library, (x, y, z), 0, 4 * k + (x > 0) * 2 + (y > 140))
        reading_room.decorate(library, k, z)
        g = Mesh()
        for y in [135.7, 140.6, 145.5, 150.4, 155.3]:
            for s in [-1, 1]:
                x = s * 2.25
                # Suspended linear diffusors are centred between the deep tie beams.
                yl = y + 1.276
                soffit = 4.305 if k < 2 else 13.43 - z
                for a in [-0.712, 0.712]:
                    g.rod(steel, (x, yl + a, soffit - 0.006), (x, yl + a, 4.079), 0.021, 12)
                    g.box(steel, x, yl + a, soffit - 0.009, 0.111, 0.086, 0.018)
                g.box(steel, x, yl, 4.115, 0.379, 2.32, 0.084)
                g.box(trim, x, yl, 4.071, 0.345, 2.298, 0.032)
                g.box(lit, x, yl, 4.047, 0.299, 2.235, 0.042)
                for a in [-1, 1]:
                    g.box(steel, x + a * 0.156, yl, 4.039, 0.013, 2.238, 0.027)
                light = lamp(
                    "Reading light", fixtures, (x, yl, z + 3.996), 99, 105, (0.793, 0.903, 1), 0.61, "AREA"
                )
                light.data.shape = "RECTANGLE"
                light.data.size_y = 2.437
            for x in [-5.212, 5.212]:
                daylight = lamp(
                    "Library window",
                    fixtures,
                    (x, y + 1.421, z + 3.3),
                    104,
                    0,
                    (0.609, 0.819, 1),
                    2.05,
                    "AREA",
                )
                daylight.rotation_euler.y = (1 if x > 0 else -1) * 1.049
            g.box(lime, 0, y - 1.08, 3.99, 12.1, 0.31, 0.611)
            for s in [-1, 1]:
                g.box(ivory, pier_axis(y - 1.08) * s, y - 1.08, 1.88, 0.33, 0.532, 3.76)
        g.finish("Library   /   lights and beams", library, (0, 0, z))


def teach():
    wall = doorwall().finish(
        "Corridor   /   sliding entry and transoms", classes, (12.4, 121.5, floor), bevel=0.007
    )
    g = Mesh()
    for side in [-1, 1]:
        for x in (6.4, 18.4, 30.4):
            g.box(lime, x * side, 127.57, 2.138, 0.214, 12.117, 4.272)
            for dz, h in [(0.117, 0.234), (0.993, 0.101), (3.064, 0.129), (4.128, 0.212)]:
                g.box(teak, side * x, 127.57, dz, 0.279, 12.117, h)
        g.box(lime, side * 33.31, 121.51, 3.59, 5.766, 0.18, 1.354)
        g.box(lime, side * 34.443, 121.51, 1.58, 3.442, 0.18, 3.156)
        for x in [30.611, 32.771]:
            g.box(teak, side * x, 121.51, 1.53, 0.181, 0.314, 3.06)
        g.box(teak, side * 31.686, 121.51, 2.903, 2.3, 0.318, 0.191)
    p = g.finish("Homerooms   /   pilasters, rails and head trim", classes, (0, 0, floor), bevel=0.008)
    for k in range(3):
        z = floor + k * step
        if k:
            instance(p, "Homerooms   /   walls", (0, 0, z))
        for side in [-1, 1]:
            for y in [124.15, 129.51]:
                reading_room.table(
                    classes, (side * 33.246, y, z), pi / 2, 30 + k * 4 + 2 * (side > 0) + (y > 128)
                )
            for j in range(4):
                reading_room.case(
                    classes,
                    (side * 30.964, 123.92 + j * 2.58, z),
                    pi / 2 * side,
                    48 + k * 8 + 4 * (side > 0) + j,
                )
            for i in range(2):
                x = side * (12.4 + 12 * i)
                first = side == 1 and k == 0 and i == 0
                if not first:
                    instance(wall, "Corridor   /   sliding entry", (x, 121.5, z))
                code = str(k + 1) + ("AB" if side == 1 else "CD")[i]
                room = collection("Classroom " + code, classes)
                teaching_wall.furnish(room, x - 5.837, 127.55, z, code)
                classwork.front(room, x, 127.55, z, code)
                windows.install(room, x, 127.55, z, k * 4 + i + side)
                text(
                    classes,
                    str(k + 1) + "  " + ("AB" if side == 1 else "CD")[i],
                    (x - 5.246, 120.956, z + 3.043),
                    pi / 2,
                    0.209,
                    teak,
                )
                # Stagger club tables and schoolwork between rooms.
                if i == 1 and k == 1:
                    for xx in [-2.37, 2.37]:
                        for y in (124.56, 129.68):
                            reading_room.table(room, (x + xx, y, z), pi, 60 + (xx > 0) * 2 + (y > 128))
                else:
                    classwork.seats(room, code, x, z)
                for xx in [-3.564, 0, 3.564]:
                    for y in [124.1, 127.55, 131]:
                        pendant(x + xx, y, z, "room", 19)
        for x in (-33.4, -27.4, -21.4, -15.4, -9.4, -3, 3, 9.4, 15.4, 21.4, 27.4, 33.4):
            pendant(x, 118.82, z, "gallery", 109)
            if abs(x) > 6:
                front_y = 114.71 if abs(x) < 18.4 else 116.71
                daylight = lamp(
                    "Daylight   /   south glazing",
                    fixtures,
                    (x, front_y, z + 2.65),
                    179,
                    0,
                    (0.70, 0.85, 1),
                    2.15,
                    "AREA",
                )
                daylight.rotation_euler.x = 1.26
                north = lamp(
                    "Daylight   /   north glazing",
                    fixtures,
                    (x, 133.168, z + 2.813),
                    247,
                    63,
                    (0.64, 0.806, 1),
                    2.02,
                    "AREA",
                )
                north["skylight"] = True
                north.rotation_euler.x = -1.14
                north.rotation_euler.z = -0.31
                north.data.shape = "RECTANGLE"
                north.data.size = 4.54
                north.data.size_y = 2.43
                if abs(x) < 30:
                    # A warm, distant bounce outside the glazing sends the silhouette
                    # of timber muntins and the curtain hems onto the writing surfaces.
                    bounce = lamp(
                        "Window  /  reflected light",
                        fixtures,
                        (x + 1.384, 137.97, z + 3.268),
                        748,
                        0,
                        (1, 0.88, 0.701),
                        0.532,
                        "AREA",
                    )
                    bounce["bounce"] = True
                    bounce.rotation_euler.x = -1.263
                    bounce.rotation_euler.z = -0.325
                    bounce.data.spread = 1.57

        for y in [128.48, 132.32]:
            for x in (-4.16, 4.16):
                pendant(x, y, z, "gallery", 106)
        if k < 2:
            lamp("Stair window", fixtures, (0, 126.11, z + 4.494), 241, 147, (1, 0.67, 0.4), 2.31, "AREA")


layers()
stairs()
reading()
teach()
STUDIES = [
    ("classroom", "21   /   Classroom 1 A", (18.02, 125.41, 1.524), (6.6, 133.0, 1.61), 19.6, -0.004),
    ("gallery", "22   /   Academic corridor", (34.88, 118.31, 6.19), (2.15, 120.59, 6.29), 23, 0.016),
    ("stairs", "23   /   Main stair", (1.54, 114.12, 6.26), (-0.51, 125.13, 6.95), 23),
    ("library", "24   /   Reference library", (-4.966, 133.216, 1.171), (0.537, 141.038, 1.423), 21.4),
]
