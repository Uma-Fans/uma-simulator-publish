"""Garden collections, palette, linked fittings and planting helpers."""

from itertools import pairwise
from math import cos, pi, sin, tau
from random import Random

import bpy
from craft import Mesh, bronze, bulb, collection, gold, instance, mat
from mathutils import Euler, Vector

garden = collection("Residences   /   Garden walks")
paths = collection("01   /   Promenades and lantern posts", garden)
green = collection("02   /   Park trees, bamboo and flowering borders", garden)
stone = collection("03   /   Raked garden and moss islands", garden)
house = collection("04   /   Cypress shelter", garden)
game = collection("05   /   Chess lawn", garden)
rose = collection("06   /   Rose tunnel", garden)
dial = collection("07   /   Armillary glade", garden)

sand = mat("Promenade • ochre fines", "c0925e", 0.82, grain=173, other="f7e2bb", bump=0.006)
grout = mat("Borders • joints", "736454", 0.92)
edge = [
    mat("Borders • " + n, c, 0.61, grain=42, other="e8c394", bump=0.002)
    for n, c in [("straw", "c2885a"), ("rose", "bf7e52"), ("chaff", "dbb585")]
]
gravel = mat("Dry garden • granite sand", "cdc5ad", 0.78, grain=140, other="fff7df", bump=0.003)
basalt = mat("Dry garden • speckled lantern", "665e53", 0.62, grain=54, other="ccc7b2", bump=0.0025)
rocks = [
    mat("Dry garden • boulder " + str(i), c, 0.89, grain=6, other="838288", bump=0.027)
    for i, c in enumerate(["393d39", "4f4840", "282d37"])
]
moss = mat("Dry garden • moss cushion", "455528", 0.9, grain=7, other="8d9f38", bump=0.021)
reeds = mat("Dry garden • split reed", "b09760", 0.57, grain=35, other="e6ca91", bump=0.005)
bamboo = mat("Dry garden • bamboo culm", "5d761e", 0.45, grain=7, other="9fad44", bump=0.001)
straw = mat("Pavilion • matting", "cba866", 0.8, grain=152, other="f8dfa6", bump=0.001)
cypress = mat("Pavilion • cypress", "8a4d2d", 0.48, grain=9, other="da965e", bump=0.0015)
slate = mat("Pavilion • fired tile", "31374f", 0.43, grain=6, other="666978", bump=0.0015)
jasper = mat("Pavilion • brick red", "8f2926", 0.41)
celadon = mat("Pavilion • celadon", "8ea881", 0.26, grain=39, other="bbd5ba", bump=0.0007)
lacquer = mat("Chess • ebonised ash", "21232b", 0.29, grain=7, other="533a36", bump=0.0004)
bone = mat("Chess • boxwood", "dda769", 0.33, grain=5, other="fff2c4", bump=0.0003)
marl = mat("Chess • dark marble", "4b2c30", 0.39, grain=4, other="86494a", bump=0.003)
pine = mat("Pergola • painted iron", "195449", 0.44, 0.26)
leaf = [
    mat("Garden • " + n, c, 0.69)
    for n, c in [
        ("holly", "275230"),
        ("clover", "477531"),
        ("lime", "8daa39"),
        ("pea", "679136"),
        ("evergreen", "275d40"),
        ("spring", "92ba48"),
    ]
]
bloom = [
    mat("Summer • " + n, c, 0.57)
    for n, c in [
        ("pink", "e45176"),
        ("rose", "be2549"),
        ("blush", "ffa19c"),
        ("ivory", "fff5d5"),
        ("iris", "7966ba"),
        ("lilac", "a28cdf"),
        ("daisy", "fffef9"),
        ("sun", "ffbf35"),
    ]
]
rng = Random(83139)
stock = {}


def put(coll, key, name, pos, draw, ang=0, scale=(1, 1, 1), bevel=0):
    if key in stock:
        return instance(stock[key], name, pos, ang, coll, scale)
    g = Mesh()
    draw(g)
    o = g.finish(name, coll, pos, ang, bevel)
    stock[key] = o
    o.scale = scale
    return o


def rotate(g, k, org, euler):
    R = Euler(euler).to_matrix()
    v = Vector(org)
    g.v[k:] = [v + R @ (Vector(p) - v) for p in g.v[k:]]


def label(coll, string, loc, size, color=gold, rot=(pi / 2, 0, 0)):
    data = bpy.data.curves.new("Garden lettering", "FONT")
    data.body = string
    data.align_x = "CENTER"
    data.align_y = "CENTER"
    data.size = size
    data.extrude = 0.001
    data.materials.append(color)
    o = bpy.data.objects.new("Gardens   /   " + string, data)
    coll.objects.link(o)
    o.location = loc
    o.rotation_euler = rot


def curve(g, m, pts, r, n=8):
    for a, b in pairwise(pts):
        g.rod(m, a, b, r, n)


def radial(a, l, z=0):
    return Vector((l * cos(a), l * sin(a), z))


def blade(g, m, p, a, l, w, z):
    v = Vector(p)
    d = radial(a, l, z)
    s = radial(a + pi / 2, w, 0.08 * l)
    c = v + d * 0.52
    g.add(m, [v, c - s, c + Vector((0, 0, 0.1 * l)), c + s, v + d], [(0, 1, 4, 2), (0, 2, 4, 3)])


def border(g, tint):
    for j in range(46):
        a = rng.random() * tau
        r = rng.uniform(0.02, 0.77)
        base = radial(a, r)
        h = rng.uniform(0.18, 0.4)
        for k in range(5):
            blade(
                g,
                rng.choice(leaf),
                base,
                a + k * 2.4,
                rng.uniform(0.13, 0.27),
                0.044,
                h * rng.uniform(0.45, 0.95),
            )
        if j % 2:
            continue
        tip = base + radial(a, 0.1, h + 0.046)
        g.rod(leaf[0], base, tip, 0.006, 4)
        flower = rng.choice(tint)
        for k in range(5):
            blade(g, flower, tip, a + k * tau / 5, 0.065, 0.032, 0.022)
        g.rod(bloom[7], tip, tip + Vector((0, 0, 0.018)), 0.017, 6)


def verge(x, y, radius):
    # Follow the nearest road edge out of a junction. Include the 119 mm
    # stone edging and the space between successive centreline samples.
    for _ in range(12):
        moved = False
        for nodes, hw, _, _ in walks.values():
            clearance = hw + radius + 0.25
            for p in nodes:
                dx, dy = x - p.x, y - p.y
                distance = dx * dx + dy * dy
                if distance < clearance * clearance:
                    scale = (clearance + 0.01) / max(distance, 1e-8) ** 0.5
                    x, y = p.x + dx * scale, p.y + dy * scale
                    moved = True
        if not moved:
            break
    return x, y


def flowers(x, y, theme, j, scale=1, z=0):
    palette = [bloom[:4], bloom[4:7], bloom[6:] + [bloom[2]]][theme]
    x, y = verge(x, y, 1.04 * scale)
    put(
        green,
        ("flowers", theme, j % 2),
        "Flowering drift",
        (x, y, z),
        lambda g: border(g, palette),
        rng.random() * tau,
        (scale, scale, rng.uniform(0.87, 1.41) * scale),
    )


def post(g):
    g.turn(basalt, 0, 0, [(0, 0.178), (0.101, 0.181), (0.19, 0.124)], 8)
    g.turn(
        pine,
        0,
        0,
        [(0.15, 0.13), (0.232, 0.139), (0.257, 0.099), (0.98, 0.079), (1.02, 0.13), (1.074, 0.14)],
        10,
    )
    g.turn(bronze, 0, 0, [(0.859, 0.087), (0.889, 0.087)], 10)
    g.turn(bulb, 0, 0, [(1.071, 0.121), (1.388, 0.157)], 6, smooth=False)
    for i in range(6):
        a = i * tau / 6
        g.rod(pine, radial(a, 0.126, 1.068), radial(a, 0.167, 1.395), 0.013, 6)
    g.turn(
        pine,
        0,
        0,
        [(1.38, 0.205), (1.415, 0.207), (1.441, 0.158), (1.571, 0.057), (1.594, 0.032)],
        6,
        smooth=False,
    )
    g.ell(bronze, 0, 0, 1.604, 0.035, 0.035, 0.042, 8)


W, E, Y = -163, 122, -91.487
routes = {}
reserved = []
walks = {}
