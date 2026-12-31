"""Refectory collections, shared tableware and material palette."""

from math import cos, pi, sin, tau
from random import Random

from craft import collection, gold, mat
from dining import commons

west = collection("Dining commons   /   West refectory")
oriels = collection("Dining commons   /   Garden salons")
setting = collection("Dining commons   /   Lacquer trays and plates")
passage = collection("Kitchen and pastry counter", west)
rng = Random(2018)
enamel, silver, china, opal, rose, bronze, ash, bbq, greens, parsley, red, squash, cream = (
    getattr(commons, key)
    for key in (
        'carbon',
        'silver',
        'porcelain',
        'opal',
        'seat',
        'bronze',
        'natural',
        'panelling',
        'leaf',
        'darkleaf',
        'cherry',
        'carrot',
        'cream',
    )
)
timber = mat("Lunch • curled maple", "a66b41", 0.39, grain=5, other="d9a367", bump=0.0004)
lacquer = mat("Lunch • urushi", "79302a", 0.19)
japan = mat("Lunch • black lacquer", "281b1f", 0.21)
blue = mat("Lunch • indigo motif", "234775", 0.26)
green = mat("Lunch • sage velvet", "4b8067", 0.65, grain=46, other="7a9f75", bump=0.00035)
piping = mat("Lunch • woven cord", "cdaf6c", 0.56)
rice = mat("Lunch • short grain rice", "e8dac8", 0.51, grain=53, other="fff8f1", bump=0.00057)
miso = mat("Lunch • miso", "ad682f", 0.18)
sakura = mat("Lunch • pickled radish", "d52d67", 0.26)
salmon = mat("Lunch • salmon", "d75932", 0.48, grain=23, other="fc9862", bump=0.00035)
glaze = mat("Lunch • grill marks", "85422c", 0.51)
curry = mat("Lunch • curry", "8b3817", 0.25, grain=15, other="bd6b27", bump=0.00049)
tea = mat("Lunch • green tea", "858343", 0.17)
golden = mat("Lunch • egg", "f7b525", 0.44, grain=26, other="ffe08d", bump=0.00031)
yuzu = mat("Lunch • yuzu", "ffdc48", 0.43)
peach = mat("Lunch • stone fruit", "e3633b", 0.39)
plum = mat("Lunch • blueberry", "45395d", 0.33)
linen = mat("Lunch • cloth", "a6c4c1", 0.72, grain=102, other="dbe3df", bump=0.00018)
leather = mat("Lunch • window seats", "af5553", 0.49, grain=22, other="dd8375", bump=0.00032)


def soft(g, m, x, y, w, d, r, levels, steps=4):
    """Loft a stack of rounded rectangles, using (height, inset) pairs."""
    v = []
    f = []
    n = 4 * (steps + 1)
    for z, offset in levels:
        for corner, (u, vv) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for j in range(steps + 1):
                a = (corner + j / steps) * pi / 2
                v.append(
                    (x + u * (w / 2 - r) + (r - offset) * cos(a), y + vv * (d / 2 - r) + (r - offset) * sin(a), z)
                )
    for i in range(0, len(v) - n, n):
        for j in range(n):
            a = i + j
            b = i + (j + 1) % n
            f.append((a, b, b + n, a + n))
    f.extend((tuple(reversed(range(n))), tuple(range(len(v) - n, len(v)))))
    g.add(m, v, f, True, flat_caps=True)


def band(g, m, x, y, profile, n=16):
    """A rolled edge. Keep the middle of the vessel open."""
    verts = [(x + r * cos(i * tau / n), y + r * sin(i * tau / n), z) for z, r in profile for i in range(n)]
    fs = []
    for j in range(len(profile)):
        for i in range(n):
            u = j * n + i
            v = j * n + (i + 1) % n
            fs.append((u, v, (v + n) % len(verts), (u + n) % len(verts)))
    g.add(m, verts, fs, True)


def cup(g, m, x, y, z, r, h, pattern=False):
    g.turn(
        m,
        x,
        y,
        [
            (z, r * 0.45),
            (z + 0.005, r * 0.45),
            (z + h * 0.23, r * 0.75),
            (z + h * 0.68, r * 0.941),
            (z + h - 0.003, r),
            (z + h, r - 0.001),
            (z + h, r - 0.004),
            (z + h - 0.012, r - 0.005),
            (z + h * 0.35, r * 0.68),
        ],
        28,
        flat_caps=True,
    )
    rim = blue if pattern else gold
    band(
        g,
        rim,
        x,
        y,
        [
            (z + h - 0.007, r - 0.001),
            (z + h - 0.005, r + 0.00023),
            (z + h - 0.005, r - 0.004),
            (z + h - 0.007, r - 0.0045),
        ],
        28,
    )
    if pattern:
        for i in range(14):
            a = tau * i / 14
            g.rod(
                blue,
                (x + r * 0.752 * cos(a), y + r * 0.752 * sin(a), z + h * 0.25),
                (x + r * 0.945 * cos(a), y + r * 0.945 * sin(a), z + h * 0.7),
                0.00105,
                5,
                0.0016,
            )


def saucer(g, x, y, z, r):
    g.turn(
        china,
        x,
        y,
        [
            (z, r * 0.69),
            (z + 0.007, r * 0.79),
            (z + 0.017, r * 0.992),
            (z + 0.021, r),
            (z + 0.022, r * 0.972),
            (z + 0.019, r * 0.932),
            (z + 0.01, r * 0.772),
        ],
        32,
        flat_caps=True,
    )
    band(g, blue, x, y, [(z + 0.019, r * 0.916), (z + 0.021, r * 0.945), (z + 0.02, r * 0.909)], 32)


def garden(g, x, y, z, n):
    # Overlapping leaves with a cupped midrib, serrated edges and contrasting tips.
    for i in range(n):
        a = tau * i / n + 0.12 * rng.random()
        h = rng.uniform(0.012, 0.035)
        r = rng.uniform(0.024, 0.039)
        vertices = []
        for j in range(6):
            for k in (-1, 0, 1):
                u = j / 5
                v = k * sin(pi * u * 0.93) * (0.012 + 0.004 * (j % 2))
                vertices.append(
                    (x + u * r * cos(a) - v * sin(a), y + u * r * sin(a) + v * cos(a), z + u * h + abs(v) * 0.42)
                )
        g.add(greens if i % 3 else parsley, vertices, [(i, i + 3, i + 4, i + 1) for i in range(15) if i % 3 != 2])
    for dx, dy, m in ((-0.009, 0.001, red), (0.012, 0.006, squash)):
        g.ell(m, x + dx, y + dy, z + 0.022, 0.012, 0.012, 0.011, 8)
        g.ell(parsley, x + dx, y + dy, z + 0.032, 0.004, 0.004, 0.002, 5)
