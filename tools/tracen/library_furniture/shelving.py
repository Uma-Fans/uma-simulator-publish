"""Modular bookcases, spine variants, headings and placements."""

from math import cos, pi, sin
from random import Random

from craft import bronze, teak
from library_furniture.joinery import (
    _board,
    _local,
    _place,
    _rings,
    _type,
    ash,
    cloth,
    foil,
    ink,
    leaves,
    maple,
    oak,
    paper,
    walnut,
    walnut_end,
    walnut_leg,
)
from library_furniture.writing import _closed, _subjects, _swivel

_SHELF_TOP = 0.138
_PITCH = 0.354
_BAY = 0.556


def _casework(g):
    # A solid back and separate uprights allow shelving to stand back-to-back.
    g.box(ash, 0, 0.118, 1.151, 2.278, 0.039, 2.258)
    # Both cornice and plinth terminate inside a wider board. Keep the
    # undersides of those overhangs and omit only the hidden top faces.
    _board(g, walnut, 0, -0.055, 0.044, 2.245, 0.348, 0.088, caps=(True, False))
    _board(g, oak, 0, -0.063, 0.093, 2.321, 0.409, 0.029)
    for x in (-1.108, 0, 1.108):
        _board(g, ash, x, -0.08, 1.19, 0.056, 0.41, 2.2, 0.005, 0.0013)
        _board(g, walnut_leg, x, -0.286, 1.19, 0.059, 0.009, 2.204, 0.002, 0.0007, div=2)
        for k in range(6):
            z = _SHELF_TOP + k * _PITCH
            for y in (-0.194, 0.022):
                for dz in (0, 0.046, -0.046):
                    # A pin on the shelf line disappears into the board on
                    # the inside. Keep the discs exposed on the outer ends.
                    if dz == 0 and x == 0:
                        continue
                    points = [
                        (x + u, y + 0.0034 * cos(i * pi / 3), z + dz - 0.012 + 0.0034 * sin(i * pi / 3))
                        for u in (-0.0283, 0.0283)
                        for i in range(6)
                    ]
                    ends = [tuple(reversed(range(6))), tuple(range(6, 12))]
                    if dz == 0:
                        ends = [ends[int(x > 0)]]
                    g.add(bronze if dz == 0 else teak, points, ends)
    for i in range(7):
        z = _SHELF_TOP + i * _PITCH
        for s in (-1, 1):
            x = s * _BAY
            _board(g, oak, x, -0.066, z - 0.016, 1.057, 0.352, 0.032, 0.004, 0.0012, div=1, split=True)
            _board(g, maple, x, -0.253, z - 0.018, 1.057, 0.022, 0.036, 0.002, 0.0009, div=1)
    _board(g, oak, 0, -0.07, 2.276, 2.31, 0.432, 0.078, caps=(True, False))
    _board(g, maple, 0, -0.071, 2.323, 2.327, 0.445, 0.016, 0.022, 0.004)
    for s in (-1, 1):
        for z in (0.144, 2.216):
            _board(g, walnut_end, s * 1.139, -0.077, z, 0.014, 0.399, 0.072, 0.004, 0.001, div=2)
        for y in (-0.22, 0.064):
            _board(g, ash, s * 1.139, y, 1.18, 0.014, 0.034, 2.02, 0.006, 0.001, div=2)
            # A dark turned bead follows each end stile between the rails.
            g.turn(
                walnut_leg,
                s * 1.146,
                y,
                [(0.178, 0.008), (0.202, 0.011), (0.218, 0.006), (2.144, 0.006), (2.16, 0.011), (2.182, 0.008)],
                8,
                flat_caps=True,
            )


def _spine(g, rng, x, z, w, d, h, shade, style, lean, title, series):
    """Separate cover boards, paper, arched spine, accession tab and gilt tooling."""
    start = len(g.v)
    front = 0.071 - d
    m = cloth[shade]
    stamp = ink if shade in (4, 5, 6, 11) else foil
    for s in (-1, 1):
        g.box(m, x + s * (w / 2 - 0.0015), 0.071 - d / 2, z + h / 2, 0.003, d, h)
    g.box(leaves, x, 0.069 - d / 2 + 0.002, z + h / 2, w - 0.0057, d - 0.008, h - 0.0055)
    r = min(0.004, w * 0.11)
    # A shallow rounded spine and hinges protect the edges of the paper.
    section = [
        (-w / 2, 0.006),
        (-w / 2, 0),
        (-w * 0.438, -r),
        (-w * 0.28, -r * 1.27),
        (w * 0.28, -r * 1.27),
        (w * 0.438, -r),
        (w / 2, 0),
        (w / 2, 0.006),
    ]
    _rings(g, m, [[(x + u, front + v, z + dz) for u, v in section] for dz in (0, h)])
    y = front - r * 1.27 - 0.00025

    def strip(mat, dz, W, H, depth):
        # Thin, flush leaf and foil transfers curve onto the binding.
        pts = [
            (x + u * W, y + max(0, abs(u * W / w) - 0.28) * 1.9 * r - depth, z + dz + v * H)
            for v in (-0.5, 0.5)
            for u in (-0.5, -0.28, 0.28, 0.5)
        ]
        g.add(mat, pts, [(k, k + 1, k + 5, k + 4) for k in range(3)])

    if style == 0:
        for dz in (0.053, h - 0.06):
            strip(stamp, dz, w * 0.86, 0.0026, 0)
            strip(stamp, dz + 0.006, w * 0.86, 0.001, 0)
        strip(stamp, h - 0.041, w * 0.42, 0.006, 0)
    if style == 1:
        strip(cloth[0 if shade != 0 else 12], h * 0.59, w * 0.69, h * 0.54, 0)
        for dz in (h * 0.316, h * 0.858):
            strip(foil, dz, w * 0.762, 0.003, 0.0001)
        stamp = foil
    if style == 2:
        strip(stamp, 0.013, w * 0.88, 0.006, 0)
        strip(stamp, h - 0.016, w * 0.88, 0.006, 0)
        strip(stamp, h - 0.026, w * 0.88, 0.002, 0)
        strip(stamp, h * 0.68, w * 0.25, 0.004, 0)
    if style == 3:
        strip(paper, h * 0.823, w * 0.73, 0.027, 0)
        for i in range(3):
            strip(ink, h * 0.8 + 0.004 * i, w * (0.22 + 0.07 * i), 0.0013, 0.00015)
        strip(stamp, h * 0.356, w * 0.68, 0.0034, 0.00015)
    strip(paper, 0.034, w * 0.68, 0.021, 0)
    strip(cloth[series % 3], 0.04, w * 0.64, 0.0021, 0.00015)
    for k in range(2):
        strip(ink, 0.028 + k * 0.004, w * (0.3 + 0.12 * k), 0.001, 0.00018)
    if title:
        _type(
            g,
            stamp,
            _subjects[shade],
            (x, y - 0.00036, z + h * 0.514),
            min(0.012, w * 0.3),
            u=(0, 0, -1),
            v=(1, 0, 0),
        )
    elif style == 1:
        for k in range(1 + series % 4):
            strip(stamp, h * 0.679 + k * 0.008, w * 0.38, 0.002, 0.00017)
    else:
        for k in range(1 + series % 3):
            strip(stamp, h * 0.57 + k * 0.007, w * rng.uniform(0.27, 0.58), 0.0016, 0.00015)
    if lean:
        # Lean from the lower right-hand corner, keeping the sole on the shelf.
        c, s = cos(lean), sin(lean)
        pivot = x + w / 2
        g.v[start:] = [
            (pivot + (a - pivot) * c + (C - z) * s, b, z + (C - z) * c - (a - pivot) * s) for a, b, C in g.v[start:]
        ]


def _shelf(g, key):
    rng = Random(39073 + key)
    # Two courses per linked mesh. Mix runs of a series, paperbacks, old folios,
    # one horizontal stack and a few loosely leaning volumes.
    for k in range(2):
        z = k * _PITCH
        x = -0.512
        if (k + key) % 4 == 1:
            for j in range(3):
                a = (key * 5 + j * 4) % len(cloth)
                n = len(g.v)
                _closed(g, a, 0.236 - 0.005 * j, 0.186, 0.033, z + 0.033 * j, _subjects[a])
                _swivel(g, n, x + 0.125, -0.096, 0.062 * sin(key + j))
            x += 0.269
        i = 0
        while x < 0.47:
            shade = rng.randrange(len(cloth))
            count = rng.choice([1, 1, 2, 3, 5, 6])
            tall = rng.uniform(0.201, 0.302)
            depth = min(0.288, tall * rng.uniform(0.79, 1.06))
            thick = rng.uniform(0.029, 0.068)
            style = rng.randrange(4)
            for j in range(count):
                w = thick * rng.uniform(0.85, 1.09)
                if x + w > 0.504:
                    break
                h = tall * rng.uniform(0.982, 1.01)
                d = depth + rng.uniform(-0.012, 0.01)
                lean = rng.uniform(0.101, 0.27) if x < 0.373 and rng.random() < 0.088 else 0
                if 0.39 < x < 0.46 and rng.random() < 0.4:
                    lean = min(0.34, (0.502 - x - w) / h)
                _spine(g, rng, x + w / 2, z, w, d, h, shade, style, lean, i % 4 == 0 or w > 0.058, j + key)
                x += w + 0.0014 + h * sin(lean)
                i += 1
            if 0.504 - x < 0.065:
                break
        # Bent brass bookend with a broad foot.
        if x < 0.483:
            # One folded sheet with a rolled crown and clipped corners.
            # The two bearing faces stay vertical and its toe sits on the shelf.
            profile = (
                (0.009, 0), (0.034, 0), (0.034, 0.004), (0.011, 0.004),
                (0.005, 0.010), (0.005, 0.125), (0.010, 0.130), (0.008, 0.134),
                (0.005, 0.134), (0.001, 0.130), (0.001, 0.008),
            )
            rings = [
                [(x + u, y, z + v - (cut if v > 0.12 else 0)) for u, v in profile]
                for y, cut in ((0.023, 0.015), (0.008, 0), (-0.126, 0), (-0.141, 0.015))
            ]
            _rings(g, bronze, rings, smooth=False)


def _heading(g, key):
    # Front shelf card, plus a large enamel aisle marker on both exposed end panels.
    category = (
        "NATURE",
        "HISTORY",
        "FICTION",
        "POETRY",
        "SPORT",
        "BIOLOGY",
        "SCIENCE",
        "TRAVEL",
        "ART",
        "MUSIC",
        "ATLAS",
        "CULTURE",
    )[key]
    for x in (-_BAY, _BAY):
        g.box(bronze, x, -0.292, 2.276, 0.38, 0.014, 0.064)
        g.box(paper, x, -0.3, 2.276, 0.359, 0.004, 0.05)
        _type(g, ink, category, (x, -0.303, 2.276), 0.029)
    for side in (-1, 1):
        x = side * 1.145
        g.box(bronze, x, -0.078, 1.862, 0.021, 0.329, 0.225)
        g.box(cloth[0], x + side * 0.012, -0.078, 1.862, 0.008, 0.32, 0.205)
        g.box(foil, x + side * 0.017, -0.078, 1.884, 0.001, 0.003, 0.122)
        for t in (-1, 1):
            number = key * 2 + (1 if side * t < 0 else 2)
            _type(g, paper, f"{number:02d}", (x + side * 0.018, -0.078 + t * 0.077, 1.88), 0.068, u=(0, side, 0))
        _type(g, foil, category, (x + side * 0.018, -0.078, 1.799), 0.027, u=(0, side, 0))


def case(coll, pos, angle=0, variant=0):
    """A two-bay case, 2.327 m wide, compatible with 304 mm back-to-back spacing."""
    shelf = _place(coll, pos, angle, "Stacks   /   double bay in ash", "stacks", _casework)
    key = variant % 12
    _place(coll, pos, angle, "Stacks   /   catalogue markers", ("markers", key), lambda g: _heading(g, key))
    rng = Random(3217 + variant)
    order = rng.sample(range(14), 6)
    for side in (-1, 1):
        for pair in range(3):
            p = _local(pos, angle, side * _BAY, 0, _SHELF_TOP + 0.00005 + pair * 2 * _PITCH)
            t = order.pop()
            _place(coll, p, angle, "Bindings   /   shelf pair", ("shelf", t), lambda g, t=t: _shelf(g, t))
    return shelf
