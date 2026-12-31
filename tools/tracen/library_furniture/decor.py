"""Periodicals, plants, catalogue and reading-area furniture."""

from math import cos, pi, sin
from random import Random

from craft import bronze, gold, iron, ivory, teak, trim
from library_furniture.joinery import (
    _board,
    _rect,
    _rings,
    _type,
    ash,
    cloth,
    fern,
    flax,
    foil,
    ink,
    ivy,
    leaves,
    maple,
    moss,
    oak,
    paper,
    piping,
    walnut,
)
from library_furniture.shelving import _spine
from library_furniture.writing import _closed, _subjects, _swivel


def _archive(g, j):
    rng = Random(43398 + j)
    for i in range(2 + j % 3):
        k = len(g.v)
        x = (i - 1.5) * 0.408
        h = rng.uniform(0.182, 0.224)
        _board(g, flax, 0, 0, h / 2, 0.362, 0.305, h, 0.005, 0.001)
        _board(g, oak, 0, 0, h - 0.014, 0.373, 0.316, 0.035, 0.006, 0.002)
        g.box(bronze, 0, -0.154, h * 0.53, 0.146, 0.009, 0.077)
        g.box(paper, 0, -0.16, h * 0.53, 0.132, 0.004, 0.062)
        _type(g, ink, f"{1994 + j * 4 + i}", (0, -0.163, h * 0.57), 0.023)
        g.rod(iron, (-0.046, -0.168, h * 0.435), (0.046, -0.168, h * 0.435), 0.005)
        for s in (-1, 1):
            g.rod(iron, (s * 0.046, -0.162, h * 0.435), (s * 0.046, -0.169, h * 0.435), 0.005)
        _swivel(g, k, x, rng.uniform(-0.029, 0.033), rng.uniform(-0.082, 0.082))


def _plant(g, key):
    # A folded leaf blade with a lighter midrib and nodding tip.
    rng = Random(key + 64359)
    r = 0.127 if key == 0 else 0.174
    g.turn(
        trim,
        0,
        0,
        [
            (0, r * 0.81),
            (0.018, r * 0.9),
            (0.023, r * 0.9),
            (0.024, r * 0.75),
            (r * 1.27, r),
            (r * 1.33, r),
            (r * 1.33, r * 0.87),
            (r * 1.19, r * 0.87),
        ],
        24,
    )
    g.turn(teak, 0, 0, [(r * 1.18, r * 0.87), (r * 1.24, r * 0.86)], 24)
    g.turn(gold, 0, 0, [(r * 1.21, r * 0.999), (r * 1.24, r * 1.003)], 24)
    for i in range(33):
        angle = i * 2.4
        drop = rng.uniform(0.9, 1.35)
        c, s = cos(angle), sin(angle)
        width = rng.uniform(0.014, 0.03) * r / 0.127
        span = r * (0.64 + 1.89 * i / 33) * rng.uniform(0.76, 1.12)
        vs, fs = [], []
        spine = []
        for j in range(12):
            f = j / 11
            radial = r * 0.18 + span * f**1.38
            x, y = c * radial, s * radial
            z = r * (1.2 + 5.5 * f - (1.88 + 2.71 * i / 33) * drop * f**2)
            w = width * (0.023 + sin(f * pi) ** 0.731)
            vs.extend([(x - s * w, y + c * w, z + w * 0.34), (x, y, z), (x + s * w, y - c * w, z + w * 0.41)])
            spine.extend(
                [(x - s * 0.00064, y + c * 0.00064, z + 0.0005), (x + s * 0.00064, y - c * 0.00064, z + 0.0005)]
            )
            if j:
                k = j * 3
                fs.extend([(k - 3, k - 2, k + 1, k), (k - 2, k - 1, k + 2, k + 1)])
        g.add(fern if i % 4 == 0 else ivy, vs, fs, True)
        g.add(fern, spine, [(q, q + 1, q + 3, q + 2) for q in range(0, 22, 2)], True)


def _illustration(g, sign, shade):
    """Hand-drawn journal marks in the local plane of the front cover."""

    def line(x, z, u, v, width=0.001):
        g.rod(sign, (x, -0.0098, z), (u, -0.0098, v), width, 5)

    def stamp(points):
        g.add(sign, [(x, -0.0097, z) for x, z in points], [tuple(range(len(points)))])

    if shade in (2, 10, 11):
        line(0, 0.065, 0, 0.164)
        for k in range(7):
            lean = (-1) ** k * (0.039 - 0.0021 * k)
            y = 0.069 + 0.011 * k
            stamp([(0, y), (0.73 * lean, y + 0.006), (lean, y + 0.028), (0.3 * lean, y + 0.019)])
    elif shade in (4, 8, 9, 13):
        for k in range(3):
            height = 0.077 + k * 0.018
            line(-0.064, height, -0.019, height + 0.03)
            line(-0.019, height + 0.03, 0.019, height)
            line(0.019, height, 0.037, height + 0.017)
            line(0.037, height + 0.017, 0.065, height)
        g.rod(sign, (0.032, -0.0092, 0.15), (0.032, -0.0101, 0.15), 0.013, 16)
    elif shade in (0, 5, 7, 14):
        for x, z, size in (
            (-0.034, 0.113, 0.018),
            (0.014, 0.132, 0.029),
            (0.046, 0.087, 0.012),
            (-0.003, 0.083, 0.009),
        ):
            stamp(
                [
                    (
                        x + size * cos(i * pi / 4) * (0.26 if i % 2 else 1),
                        z + size * sin(i * pi / 4) * (0.26 if i % 2 else 1),
                    )
                    for i in range(8)
                ]
            )
    else:
        for n in range(4):
            g.arch(sign, 0, -0.0095, 0.095, 0.027 + 0.008 * n, 0.033 + 0.008 * n, 0.002, 0.0006, N=12)
            line(0.027 + 0.008 * n, 0.095, 0.027 + 0.008 * n, 0.077)
            line(-0.027 - 0.008 * n, 0.095, -0.027 - 0.008 * n, 0.077)


def _periodicals(g):
    _board(g, oak, 0, 0, 0.047, 2.137, 0.373, 0.089)
    for x in (-1.075, 0, 1.075):
        _board(g, ash, x, 0, 0.516, 0.057, 0.427, 1.03)
    _board(g, maple, 0, 0, 1.032, 2.226, 0.47, 0.052)
    g.box(ash, 0, 0.191, 0.512, 2.13, 0.037, 1.02)
    for s in (-1, 1):
        for i in range(3):
            z = 0.095 + i * 0.307
            x = s * 0.537
            _board(g, oak, x, 0, z, 1.048, 0.424, 0.027, 0.005, 0.001)
            if i:
                _board(g, oak, x, 0.04, z + 0.111, 1.048, 0.075, 0.196)
                for j in range(5):
                    # Face-out periodicals on sloped ledges.
                    begin = len(g.v)
                    shade = (j * 7 + i * 2 + s) % len(cloth)
                    sign = ink if shade in (4, 5, 6, 11) else foil
                    g.box(cloth[shade], 0, 0, 0.123, 0.184, 0.018, 0.246)
                    g.box(leaves, 0.003, 0, 0.124, 0.176, 0.013, 0.247)
                    _type(g, sign, _subjects[shade], (0, -0.0096, 0.202), 0.025)
                    _type(g, sign, f"{i + j + 8:02d}", (0, -0.0097, 0.039), 0.014)
                    _illustration(g, sign, shade)
                    a = -0.432
                    g.v[begin:] = [
                        (
                            x + (j - 2) * 0.199 + u,
                            -0.129 + v * cos(a) - w * sin(a),
                            z + 0.018 + v * sin(a) + w * cos(a),
                        )
                        for u, v, w in g.v[begin:]
                    ]
                _board(g, walnut, x, -0.156, z + 0.032, 1.044, 0.023, 0.042)
                g.box(gold, x, -0.168, z + 0.04, 1.034, 0.002, 0.003)
            else:
                for j in range(3):
                    begin = len(g.v)
                    for k in range(3 + j):
                        t = (i + j + k + s) % len(cloth)
                        _closed(g, t, 0.268, 0.192, 0.037, z + 0.014 + k * 0.037, _subjects[t])
                    _swivel(g, begin, x + 0.324 * (j - 1), -0.058, 0.104 * sin(j + s))
    for s in (-1, 1):
        g.box(bronze, s * 0.557, -0.235, 1.032, 0.384, 0.008, 0.044)
        _type(g, foil, "JOURNALS", (s * 0.557, -0.24, 1.032), 0.025)


def _pouf(g):
    _board(g, walnut, 0, 0, 0.043, 0.396, 0.396, 0.082, 0.028, 0.005)
    _board(g, moss, 0, 0, 0.249, 0.446, 0.446, 0.362, 0.047, 0.027)
    _board(g, piping, 0, 0, 0.333, 0.449, 0.449, 0.005, 0.047, 0.001)


def _stool(g):
    _board(g, cloth[8], 0, 0, 0.298, 0.324, 0.292, 0.045, 0.023, 0.008)
    for s in (-1, 1):
        for t in (-1, 1):
            _rings(
                g,
                cloth[8],
                [
                    [(s * x + a, t * x * 0.87 + b, z) for a, b in _rect(0.041, 0.041, 0.006)]
                    for x, z in ((0.143, 0), (0.122, 0.284))
                ],
            )
        _board(g, cloth[8], s * 0.136, 0, 0.097, 0.035, 0.246, 0.027, 0.005)
        _board(g, cloth[8], 0, s * 0.108, 0.248, 0.26, 0.028, 0.067, 0.005)


def _catalogue(g):
    _board(g, walnut, 0, 0, 0.039, 1.59, 0.488, 0.078)
    _board(g, oak, 0, 0, 0.493, 1.611, 0.514, 0.851)
    _board(g, maple, 0, 0, 0.928, 1.664, 0.56, 0.044)
    for i in range(6):
        for j in range(5):
            x = (i - 2.5) * 0.258
            z = 0.167 + j * 0.163
            _board(g, oak if (j + i) % 3 else ash, x, -0.261, z, 0.249, 0.038, 0.153, 0.006)
            g.box(bronze, x, -0.282, z + 0.018, 0.11, 0.007, 0.052)
            g.box(paper, x, -0.286, z + 0.018, 0.097, 0.003, 0.043)
            k = 6 * j + i
            _type(g, ink, f"{3 * k:02d}-{3 * k + 2:02d}", (x, -0.288, z + 0.018), 0.017)
            g.rod(bronze, (x - 0.044, -0.312, z - 0.023), (x + 0.044, -0.312, z - 0.023), 0.007, 8)
            for s in [-1, 1]:
                g.rod(bronze, (x + s * 0.044, -0.281, z - 0.023), (x + s * 0.044, -0.312, z - 0.023), 0.006, 8)
            g.rod(iron, (x, -0.28, z - 0.054), (x, -0.29, z - 0.054), 0.007, 10)
    for x in (-0.26, 0.26):
        g.rod(bronze, (x, 0, 0.95), (x, 0, 1.245), 0.008)
    _board(g, walnut, 0, 0, 1.178, 0.65, 0.036, 0.151)
    g.box(cloth[0], 0, -0.02, 1.178, 0.623, 0.008, 0.124)
    _type(g, foil, "CATALOGUE", (0, -0.025, 1.178), 0.063)


def _trolley(g):
    """Return cart, with turned casters, two rails and books waiting to go back."""
    for s in (-1, 1):
        x = s * 0.403
        for t in (-1, 1):
            y = t * 0.163
            g.rod(iron, (x, y - 0.013, 0.049), (x, y + 0.013, 0.049), 0.049, 20)
            g.rod(bronze, (x, y - 0.016, 0.049), (x, y + 0.016, 0.049), 0.032, 16)
            for p in (-1, 1):
                g.box(iron, x, y + p * 0.018, 0.083, 0.031, 0.005, 0.078)
            g.rod(bronze, (x, y - 0.024, 0.049), (x, y + 0.024, 0.049), 0.007, 10)
            g.rod(bronze, (x, y, 0.104), (x, y, 0.952), 0.014, 12)
            g.ell(bronze, x, y, 0.952, 0.015, 0.015, 0.015, 8)
        g.rod(bronze, (x, -0.163, 0.952), (x, 0.163, 0.952), 0.014, 12)
        g.rod(walnut, (x, -0.118, 0.952), (x, 0.118, 0.952), 0.019, 12)
        g.box(cloth[0], x, 0, 0.461, 0.019, 0.311, 0.612)
    for z in (0.15, 0.459, 0.779):
        _board(g, oak, 0, 0, z, 0.87, 0.394, 0.03, 0.013)
        _board(g, walnut, 0, -0.195, z + 0.018, 0.859, 0.015, 0.04, 0.005)
        _board(g, walnut, 0, 0.195, z + 0.04, 0.859, 0.015, 0.083, 0.005)
        g.box(bronze, 0, -0.205, z + 0.014, 0.226, 0.007, 0.029)
        _type(g, paper, "RETURNS", (0, -0.209, z + 0.014), 0.016)
    rng = Random(451)
    for x in (-0.193, 0.151):
        for j in range(4):
            shade = rng.randrange(len(cloth))
            start = len(g.v)
            _closed(g, shade, 0.248, 0.178, 0.036, 0.165 + 0.036 * j, _subjects[shade])
            _swivel(g, start, x, 0.02, rng.uniform(-0.18, 0.18))
    for j in range(11):
        _spine(
            g,
            rng,
            -0.321 + 0.049 * j,
            0.474,
            0.046,
            0.195,
            0.22 + rng.uniform(-0.033, 0.021),
            rng.randrange(len(cloth)),
            j % 4,
            0.267 if j == 10 else 0,
            True,
            j,
        )
    for j in range(2):
        start = len(g.v)
        _closed(g, 7 - j, 0.274, 0.193, 0.037, 0.794 + 0.037 * j, _subjects[7 - j])
        _swivel(g, start, 0.128, 0, 0.072 * (-1) ** j)


def pier_axis(y):
    # Recess the first pair with their haunches. Keep 288 mm clear
    # beyond the 5.5 m approach line for the 255 mm walking capsule.
    return 5.953 if y < 135 else 5.823


def _brackets(g):
    # Quarter-round haunches match the drop beams. Long picture rails run
    # above the windows, and timber fillets mark the plaster ceiling margin.
    for s in (-1, 1):
        for y in (134.62, 139.52, 144.42, 149.32, 154.22):

            def point(u, v, s=s, y=y):
                return (s * (pier_axis(y) - 0.073 - u), 3.697 - v)

            arc = [point(0.69 - 0.635 * sin(k * pi / 24), 0.66 - 0.66 * cos(k * pi / 24)) for k in range(13)]
            outline = [point(0, 0)] + arc + [point(0, 0.66)]
            g.polygon(ivory, outline if s > 0 else outline[::-1], y, 0.335)
        for z, h, d, m in [(3.951, 0.088, 0.138, oak), (3.888, 0.035, 0.105, walnut), (4.151, 0.147, 0.179, ivory)]:
            g.box(m, s * 5.996, 145.96, z, d, 23.69, h)
        for x in (1.268, 4.333):
            for y in (137.55, 142.38, 147.31, 152.18):
                g.box(trim, x * s, y, 4.27, 0.604, 0.387, 0.068)
                for j in range(11):
                    g.box(iron, x * s, y + 0.026 * (j - 5), 4.235, 0.528, 0.009, 0.004)
