"""Town palette, signs, linked streetscape pieces and pavement details."""

from math import cos, pi, sin, tau
from random import Random

from craft import bulb, instance, iron, ivory, mat, navy, shade, sill, teak, trim
from joinery import Form, arc_rect
from mathutils import Vector


def finish(n, c, r=0.52, metal=0.0, **kwargs):
    return mat("Town   /   " + n, c, r, metal, **kwargs)


sky = finish("Shopfront", "52718b", 0.21, 0.264, glow=0.105, night=0.5)
reflection = finish("Upper lights", "69869d", 0.219, 0.21, night=0.131)
night = finish("Occupied rooms", "97a9b8", 0.32, 0.17, night=1.141)
pink = finish("Carousel", "e56875", 0.27)
lacquer = finish("Vermilion", "c03c32", 0.354)
tangerine = finish("Orange", "f29a25", 0.276)
aqua = finish("Aqua", "329399", 0.317)
sun = finish("Sunburst", "f6cf42", 0.321)
blue = finish("Coated blue", "3180bf", 0.31)
vine = finish("Climbing vine", "438147", 0.794)
clay = finish("Flower pots", "b37053", 0.55)
copper = finish("Railings", "754333", 0.445, 0.51)
stone = finish(
    "Sienna flags",
    "daaa72",
    0.68,
    grain=7,
    other="bf8452",
    coursing=(0.293, 0.238, "704b38", 0.003, 0.061),
    floor=True,
    bump=0.009,
)
walk = finish(
    "Slate flags",
    "b0b6b6",
    0.72,
    grain=19,
    other="989d98",
    coursing=(0.438, 0.291, "646965", 0.003, 0.5),
    floor=True,
    bump=0.008,
)
green = finish("Public lawn", "639830", 0.86, grain=6, other="9dbf53", bump=0.022)
bark = finish("Maple branches", "654633")
leaf = [
    finish("City greens " + str(i), h, 0.8, grain=14, other="628841", bump=0.024)
    for i, h in enumerate(["216933", "327633", "539243", "67af37", "95c146"])
]
cloth = finish("Awnings • cotton", "fff2d4", 0.726, grain=180, other="f1e9dc", bump=0.0006)
road = finish("Asphalt", "62676d", 0.848, grain=24, other="797f81", bump=0.003)
fascia = [lacquer, blue, aqua, tangerine, navy, pink, copper, vine]
shopnames = [
    ("パン工房", "BAKERY"),
    ("山田青果", "GREEN GROCER"),
    ("花と緑", "FLOWERS"),
    ("御菓子司", "CONFECTIONERY"),
    ("古書堂", "BOOKS"),
    ("喫茶店", "CAFE"),
    ("時計店", "WATCHES"),
    ("自転車", "BICYCLES"),
    ("珈琲焙煎", "COFFEE"),
    ("食事処", "DINING"),
    ("鮮魚店", "FISH MARKET"),
    ("写真館", "PHOTOGRAPHY"),
    ("山川薬局", "PHARMACY"),
    ("茶の店", "GREEN TEA"),
    ("洋品店", "CLOTHING"),
    ("文房具", "STATIONERY"),
]
press = None
cache = {}


def typeface(g, m, text, x, y, z, h, w=None):
    if w is None:
        w = h * sum(1.137 if ord(c) > 127 else 0.738 for c in text)
    press.imprint(g, m, text, x, -y, z, w, h)


def item(coll, func, x, y, z=0, a=0, *args, scale=1):
    key = func, args
    title = "Town   /   " + func.__name__.replace("_", " ").title()
    if key not in cache:
        g = Form()
        func(g, *args)
        obj = g.finish(title, coll, (x, y, z), a)
        cache[key] = obj
    else:
        obj = instance(cache[key], title, (x, y, z), a, coll)
    obj.scale = (scale,) * 3
    return obj


def summer_maple(g, seed):
    """The maple rows have open crowns, including the view up from the grates."""
    u = Random(1287 + seed).uniform

    def offset(a, r, z):
        return Vector((r * cos(a), r * sin(a), z))

    def spray(base, tip, a, hue):
        # Opposite pairs alternate along a shoot. Incline the leaves away
        # from the midrib to catch light on either side of the street.
        g.rod(bark, base, tip, 0.015, 4, 0.004)
        for i in range(8):
            node = base.lerp(tip, (i + 1) / 8)
            for side in (-1, 1):
                b = a + side * u(0.37, 1.68)
                length = u(0.226, 0.414)
                edge = offset(b + pi / 2, length * 0.37, length * u(-0.32, 0.32))
                axis = offset(b, length, length * u(-0.91, 0.78))
                mid = node + 0.47 * axis
                colour = min(4, max(0, round(hue + u(-1.42, 1.14) + i * 0.09)))
                g.add(leaf[colour], [node, mid - edge, node + axis, mid + edge], [(0, 1, 2, 3)])

    g.turn(bark, 0, 0, [(0, 0.258), (0.38, 0.172), (1.78, 0.132), (2.76, 0.104), (4.79, 0.043)], 10)
    phase = u(0, tau)
    for i in range(11):
        a = phase + i * 2.4 + u(-0.17, 0.17)
        root = Vector((0, 0, 1.76 + i * 0.254))
        radius = (1.575 if i < 7 else 1.31 - 0.35 * (i - 7)) * u(0.87, 1.07)
        tip = offset(a, radius, 3.05 + i * 0.263)
        joint = root.lerp(tip, 0.55) + offset(a + pi / 2, u(-0.2, 0.19), -0.18)
        g.rod(bark, root, joint, 0.074, 6, 0.051)
        g.rod(bark, joint, tip, 0.053, 5, 0.024)
        for j in range(5):
            b = a + j * 2.4
            stem = joint.lerp(tip, 0.26 + j * 0.185)
            twig = stem + offset(b, u(0.395, 0.769), u(0.32, 0.798))
            g.rod(bark, stem, twig, 0.027, 4, 0.013)
            hue = 0.4 + i * 0.205 + u(-0.48, 0.68)
            for k in range(4):
                c = b + k * 2.4
                base = stem.lerp(twig, 0.34 + k * 0.22)
                end = base + offset(c, u(0.322, 0.58), u(-0.29, 0.41))
                spray(base, end, c, hue)


def planter(g, kind):
    g.skin(clay, [
        [(u, v, z) for u, v in arc_rect(w, d, 0.023, 1)]
        for z, w, d in ((0, 0.888, 0.339), (0.409, 1.014, 0.398))
    ], smooth=False)
    g.rounded(ivory, 0, 0, 0.407, 1.045, 0.436, 0.061, 0.021, 0.006)
    g.box(teak, 0, 0, 0.443, 0.992, 0.38, 0.022)
    for i in range(25):
        x = 0.455 * sin(4.93 * i)
        y = 0.157 * cos(1.93 * i)
        z = 0.621 + 0.128 * cos(i * 1.295)
        g.rod(vine, (x, y, 0.451), (x + 0.025, y, z), 0.007, 5)
        g.ell(leaf[i % 4], x, y, z - 0.047, 0.084, 0.083, 0.109, 5)
        if i % 2:
            g.ell(
                (pink, sun, trim, lacquer)[(kind + i // 3) % 4],
                x + 0.025,
                y,
                z + 0.041,
                0.052,
                0.049,
                0.049,
                5,
            )


def arc_lamp(g, banner):
    g.turn(iron, 0, 0, [(0, 0.126), (0.186, 0.126), (0.32, 0.101), (0.461, 0.079), (3.821, 0.047)], 12)
    # Two raised beads, a flared casting and four radial hold-downs.
    g.turn(iron, 0, 0, [(0, 0.163), (0.046, 0.163), (0.064, 0.123)], 12, caps=(False, False))
    g.turn(iron, 0, 0, [(0.351, 0.091), (0.358, 0.109), (0.376, 0.109), (0.387, 0.087)], 12)
    for i in range(4):
        a = pi / 4 + i * pi / 2
        g.turn(iron, 0.141 * cos(a), 0.141 * sin(a), [(0.044, 0.012), (0.069, 0.012)], 6, smooth=False)
    if banner:
        for k in range(3):
            g.pipe(
                iron,
                [(-1.116 * u / 9, 0, 3.376 + 0.163 * k + 0.44 * sin(u * pi / 16)) for u in range(10)],
                0.018,
                7,
            )
        g.ell(bulb, -0.939, 0, 3.606, 0.167, 0.167, 0.156, 12)
        g.turn(
            iron, -0.939, 0,
            [(3.728, 0.154), (3.737, 0.181), (3.754, 0.181), (3.795, 0.064), (3.828, 0.047)],
            12, flat_caps=True,
        )
        # The scrolls share an end pin and carry a short pendant.
        g.turn(iron, -1.116, 0, [(3.764, 0.009), (3.805, 0.033), (4.145, 0.029), (4.202, 0.006)], 8)
        g.turn(iron, -0.939, 0, [(3.824, 0.023), (3.991, 0.023)], 8)
        for h in (3.376, 3.539, 3.702):
            g.turn(iron, 0, 0, [(h - 0.035, 0.063), (h + 0.035, 0.063)], 12, flat_caps=True)
        g.rod(iron, (-0.641, 0, 3.086), (0.046, 0, 3.086), 0.022, 8)
        g.polygon(
            lacquer,
            [(-0.568, 2.153), (-0.349, 2.33), (-0.138, 2.153), (-0.138, 3.082), (-0.568, 3.082)],
            0,
            0.021,
        )
        g.box(trim, -0.355, -0.011, 2.696, 0.106, 0.006, 0.731)
    else:
        # Terminate the opal diffuser inside both collars. The four guards
        # then follow the outside of the glass all the way to the socket.
        g.turn(
            bulb, 0, 0,
            [(3.609, 0.137), (3.619, 0.151), (3.638, 0.181), (3.676, 0.223),
             (3.727, 0.253), (3.784, 0.265), (3.841, 0.257), (3.883, 0.228)],
            20, caps=(False, False),
        )
        g.turn(
            iron, 0, 0,
            [(3.864, 0.274), (3.874, 0.292), (3.901, 0.292), (3.918, 0.254),
             (3.956, 0.21), (4.029, 0.041), (4.058, 0.041), (4.069, 0.025)],
            18, flat_caps=True,
        )
        for i in range(4):
            a = pi / 4 + i * pi / 2
            g.pipe(
                iron,
                [(r * cos(a), r * sin(a), z) for r, z in
                 ((0.157, 3.609), (0.199, 3.637), (0.242, 3.675), (0.271, 3.726),
                  (0.282, 3.784), (0.274, 3.842), (0.261, 3.885))],
                0.012, 6,
            )
        g.turn(
            iron, 0, 0, [(3.514, 0.086), (3.597, 0.159), (3.602, 0.187), (3.619, 0.187)],
            16, flat_caps=True,
        )


# Run the middle conductor beside the shaft instead of through its centre.
WIRE_OFFSETS = (-0.599, -0.296, 0.231, 0.417, 0.603)


def cable_post(g):
    g.turn(sill, 0, 0, [(0, 0.164), (8.694, 0.093)], 12)
    for z in (3.7, 5.74, 6.11, 7.55, 7.82, 8.28):
        g.turn(iron, 0, 0, [(z, 0.157), (z + 0.04, 0.157)], 10)
    g.box(iron, 0, 0, 8.118, 0.085, 1.36, 0.085)
    for side in (-1, 1):
        g.rod(iron, (0, side * 0.112, 7.572), (0, side * 0.556, 8.088), 0.024, 8)
        g.box(iron, 0, side * 0.556, 8.105, 0.097, 0.089, 0.118)
        g.rod(iron, (-0.061, side * 0.556, 8.114), (0.061, side * 0.556, 8.114), 0.021, 6)
    for y in WIRE_OFFSETS:
        # Shed lips, narrow neck and a grooved porcelain crown at cable level.
        g.turn(
            trim, 0, y,
            [(8.156, 0.034), (8.171, 0.034), (8.176, 0.069), (8.198, 0.037),
             (8.214, 0.037), (8.218, 0.068), (8.244, 0.038), (8.264, 0.049), (8.288, 0.043)],
            10, flat_caps=True, caps=(False, True),
        )
    g.turn(sill, 0, 0.475, [(5.807, 0.269), (6.721, 0.269)], 16)
    g.box(iron, 0, 0.211, 6.173, 0.26, 0.404, 0.186)
    for z in (5.81, 6.677):
        g.turn(
            iron, 0, 0.475, [(z, 0.267), (z + 0.006, 0.277), (z + 0.035, 0.277), (z + 0.041, 0.267)],
            16, caps=(False, False),
        )
    for z in (0.28, 0.54, 0.8, 1.06, 1.32):
        g.turn(sun, 0, 0, [(z, 0.171), (z + 0.122, 0.171)], 10)


def crosswalk(g, w):
    for i in range(10):
        g.box(trim, 0, ((i + 0.5) / 10 - 0.5) * w, 0.041, 3.274, w * 0.055, 0.007)
    for s in (-1, 1):
        g.box(trim, s * 2.336, -s * w * 0.25, 0.041, 0.175, w * 0.469, 0.007)


def paving_detail(g):
    g.box(sun, 0, 0, 0.004, 2.015, 0.404, 0.008)
    for j in range(4):
        g.box(tangerine, 0, (j - 1.5) * 0.084, 0.012, 1.944, 0.022, 0.013)


def bollard(g):
    g.turn(
        iron,
        0,
        0,
        [(0, 0.146), (0.052, 0.12), (0.063, 0.077), (0.932, 0.064), (0.973, 0.086), (0.999, 0.086)],
        10,
    )
    g.turn(sun, 0, 0, [(0.864, 0.068), (0.912, 0.068)], 12)
    g.ell(iron, 0, 0, 1.004, 0.086, 0.086, 0.066, 10)


def tree_grate(g):
    g.rounded(shade, 0, 0, 0.026, 1.274, 0.826, 0.052, 0.086, 0.006)
    g.rounded(iron, 0, 0, 0.057, 1.13, 0.766, 0.021, 0.071, 0.004)
    for x in range(-5, 6):
        g.box(sill, x * 0.092, 0, 0.075, 0.015, 0.721, 0.018)
    g.turn(teak, 0, 0, [(0.067, 0.36), (0.088, 0.36)], 14)
