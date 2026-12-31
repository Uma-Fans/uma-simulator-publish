"""Books, handwriting and study accessories for the shared desks."""

from itertools import pairwise
from math import cos, pi, sin, tau
from random import Random

from craft import bronze, iron, teak, trim
from library_furniture.joinery import (
    _board,
    _rings,
    _type,
    cloth,
    flax,
    foil,
    ink,
    leaves,
    maple,
    oak,
    paper,
    walnut,
)


def _swivel(g, begin, x, y, a):
    c, s = cos(a), sin(a)
    g.v[begin:] = [(x + u * c - v * s, y + u * s + v * c, z) for u, v, z in g.v[begin:]]


def _print(g, m, text, x, y, z, h=0.012):
    _type(g, m, text, (x, y, z), h, v=(0, 1, 0))


def _quad(g, m, x, y, z, w, d):
    g.add(m, [(x + s * w / 2, y + t * d / 2, z) for s, t in [(-1, -1), (1, -1), (1, 1), (-1, 1)]], [(0, 1, 2, 3)])


_subjects = (
    "STARS",
    "RELAY",
    "FLORA",
    "ATLAS",
    "HILLS",
    "ATLAS",
    "ART",
    "POEMS",
    "MILES",
    "DAWN",
    "TREES",
    "FIELD",
    "PACE",
    "WIND",
    "SKY",
)


def _closed(g, shade, w, d, h, z, title):
    # Clothbound boards overhang a block of warm paper by three millimetres.
    m = cloth[shade]
    stamp = ink if shade in (4, 5, 6, 11) else foil
    g.box(leaves, 0, 0.001, z + h / 2, w - 0.008, d - 0.009, h - 0.005)
    for t in (0.0015, h - 0.0015):
        g.box(m, 0, 0, z + t, w, d, 0.003)
    for dz in (0.23, 0.31, 0.58, 0.87):
        g.box(paper, 0, 0.5 * d - 0.0035, z + h * dz, w - 0.008, 0.0003, 0.00056)
        for s in (-1, 1):
            g.box(paper, s * (0.5 * w - 0.004), 0, z + h * dz, 0.0003, d - 0.007, 0.00056)

    def bound(material, left, right, dy):
        section = [
            (0.005, 0),
            (0.005, h),
            (-0.002, h),
            (-0.004, h - 0.003),
            (-0.005, h * 0.68),
            (-0.005, h * 0.32),
            (-0.004, 0.003),
            (-0.002, 0),
        ]
        _rings(g, material, [[(x, -d / 2 + dy + y, z + t) for y, t in section] for x in [left, right]])

    bound(m, -w / 2, w / 2, 0)
    for side in (-1, 1):
        x = side * w * 0.42
        bound(stamp, x - 0.0015, x + 0.0015, -0.00045)
        bound(stamp, x + 0.003, x + 0.004, -0.00046)
    _type(g, stamp, title, (0, -d / 2 - 0.0054, z + h / 2), min(0.012, h * 0.38))
    for s in (-1, 1):
        _quad(g, stamp, s * (w * 0.5 - 0.022), 0, z + h + 0.0001, 0.001, d - 0.038)
        _quad(g, stamp, 0, s * (d * 0.5 - 0.019), z + h + 0.0001, w - 0.044, 0.001)
    _print(g, stamp, title, 0, 0.018, z + h + 0.0002, 0.019)
    _print(g, stamp, "TRACEN", 0, -0.044, z + h + 0.0002, 0.008)
    for k in range(7):
        t = k * pi / 7
        _quad(g, stamp, 0.018 * cos(t), -0.011 + 0.012 * sin(t), z + h + 0.0002, 0.003, 0.002)


def _stack(g, j):
    rng = Random(j + 15)
    z = 0
    for t in range(2 + j % 3):
        i = (j * 3 + t * 4) % len(cloth)
        start = len(g.v)
        h = rng.uniform(0.018, 0.047)
        _closed(g, i, 0.294 - t * 0.016, 0.208 - t * 0.008, h, z, _subjects[i])
        _swivel(g, start, rng.uniform(-0.022, 0.022), rng.uniform(-0.022, 0.022), rng.uniform(-0.242, 0.242))
        z += h


def _pencil(g, x, y, z, a):
    start = len(g.v)
    g.rod(cloth[4], (-0.074, 0, z + 0.004), (0.062, 0, z + 0.004), 0.0042, 6)
    g.rod(foil, (-0.08, 0, z + 0.004), (-0.069, 0, z + 0.004), 0.0045, 12)
    g.rod(cloth[13], (-0.089, 0, z + 0.004), (-0.08, 0, z + 0.004), 0.004, 10)
    g.rod(maple, (0.062, 0, z + 0.004), (0.076, 0, z + 0.004), 0.004, 8, 0.0013)
    g.rod(ink, (0.076, 0, z + 0.004), (0.079, 0, z + 0.004), 0.0013, 6, 0.00015)
    _swivel(g, start, x, y, a)


def _letter(g):
    # Letterpress stationery, a tucked envelope and wire-rimmed spectacles.
    for i in range(4):
        g.box(paper, 0, 0, 0.00052 + i * 0.001, 0.21, 0.279, 0.001, i * 0.033)
    _print(g, cloth[0], "TRACEN", 0, 0.1, 0.0042)
    _quad(g, cloth[10], 0, 0.082, 0.0042, 0.155, 0.0016)
    rng = Random(21)
    for j in range(16):
        if j in (2, 9):
            continue
        w = rng.uniform(0.112, 0.147)
        _quad(g, ink, w * 0.5 - 0.072, 0.069 - 0.008 * j, 0.00422, w, 0.0008)
    _print(g, ink, "M S", 0.05, -0.083, 0.0042, 0.009)
    start = len(g.v)
    g.box(flax, 0, 0, 0.001, 0.166, 0.096, 0.002)
    g.add(paper, [(-0.083, 0.048, 0.0022), (0, -0.015, 0.0022), (0.083, 0.048, 0.0022)], [(0, 1, 2)])
    g.turn(cloth[1], 0, -0.013, [(0.0023, 0.01), (0.004, 0.009)], 14)
    _swivel(g, start, 0.219, -0.041, -0.18)
    start = len(g.v)
    for side in (-1, 1):
        x = side * 0.034
        for j in range(20):

            def pt(k, x=x):
                return x + 0.026 * cos(k * tau / 20), 0.021 * sin(k * tau / 20), 0.013 + 0.002 * sin(k * tau / 20)

            g.rod(bronze, pt(j), pt(j + 1), 0.0012, 6)
        g.rod(bronze, (x * 1.76, 0, 0.013), (x * 1.83, 0.021, 0.006), 0.0013, 6)
        g.rod(ink, (x * 1.83, 0.021, 0.006), (-x, 0.034, 0.0065 + side * 0.0015), 0.00155, 8)
    g.rod(bronze, (-0.008, 0, 0.013), (0.008, 0, 0.013), 0.00125, 6)
    _swivel(g, start, 0.022, -0.057, -0.34)
    _pencil(g, -0.141, -0.017, 0, 1.31)


def _study(g, j):
    # Build paper and ink on the flat then bend the whole signature together.
    cover = cloth[[0, 1, 7][j]]
    w = 0.164
    d = 0.243
    for side in (-1, 1):
        g.box(cover, side * 0.086, 0, 0.0025, 0.171, 0.26, 0.005)
    start = len(g.v)

    def ruled(g, m, x, y, z, width, depth):
        n = 1 + int(width / 0.006)
        pts = [(x + width * (k / n - 0.5), y + dy * depth, z) for k in range(n + 1) for dy in (-0.5, 0.5)]
        g.add(m, pts, [(k, k + 2, k + 3, k + 1) for k in range(0, 2 * n, 2)])

    for side in (-1, 1):
        # A stack of leaves with a central valley and curled fore-edge.
        strips = []
        for k in range(29):
            x = w * (k / 28 - 0.5) + side * (w / 2 + 0.001)
            strips.append([(x, a * d / 2, z) for a, z in [(-1, -0.021), (1, -0.021), (1, 0), (-1, 0)]])
        _rings(g, paper, strips)
        for dz in (-0.003, -0.007, -0.012, -0.019):
            for a in (-1, 1):
                for left, right in pairwise(strips):
                    g.add(
                        leaves,
                        [
                            (x, a * (d / 2 + 0.0001), dz + h)
                            for x, h in [
                                (left[0][0], 0),
                                (left[0][0], 0.0006),
                                (right[0][0], 0.0006),
                                (right[0][0], 0),
                            ]
                        ],
                        [(0, 1, 2, 3)],
                    )
        x = side * 0.084
        _print(g, ink, ["HERBARIUM", "SPLITS", "JOURNAL"][j], x, 0.097, 0.0006, 0.012)
        _print(g, ink, str(18 + j * 8 + (side + 1) // 2), x, -0.108, 0.0004, 0.006)
        rng = Random(j * 17 + side)
        captions = (("LEAF STUDY", "IN BLOOM"), ("MORNING", "EVENING"), ("MONDAY", "TUESDAY"))
        _print(g, cover, captions[j][int(side == 1)], x, -0.043, 0.0006, 0.0065)
        for k in range(6):
            cursor = x - 0.051
            limit = x + rng.uniform(0.005 if k == 5 else 0.042, 0.055)
            while cursor < limit - 0.004:
                width = min(rng.uniform(0.006, 0.02), limit - cursor)
                ruled(g, ink, cursor + width * 0.5, -0.055 - k * 0.006, 0.00042, width, 0.00124)
                cursor += width + 0.002
        if j == 0:
            for k in range(8):
                y = -0.03 + k * 0.013
                x0 = x + 0.067 * y + 0.012 * sin(k * 0.36)
                g.rod(
                    cloth[3],
                    (x0, y, 0.001),
                    (x + 0.067 * (y + 0.013) + 0.012 * sin((k + 1) * 0.36), y + 0.013, 0.001),
                    0.0008,
                    5,
                )
                s = (-1) ** (k + 1)
                width = (0.034 - k * 0.0019) * s * (1.13 if side == -1 else 0.8)
                length = 0.009 if side == -1 else 0.021
                lower = [(0, 0), (0.36, 0.002), (0.72, 0.4 * length), (1, length)]
                upper = [(1, length), (0.59, 0.85 * length), (0.26, 0.585 * length), (0, 0)]
                for color, outline in [(cloth[3], lower), (cloth[10], upper)]:
                    g.add(color, [(x0 + width * u, y + v, 0.0011) for u, v in outline], [(0, 1, 2, 3)])
            if side == 1:
                for k in range(6):
                    g.ell(
                        cloth[9 if k % 2 else 13],
                        x + 0.011 + 0.008 * cos(k * pi / 3),
                        0.069 + 0.008 * sin(k * pi / 3),
                        0.0013,
                        0.006,
                        0.005,
                        0.0003,
                        8,
                    )
                g.ell(cloth[4], x + 0.011, 0.069, 0.0018, 0.004, 0.004, 0.0003, 8)
        else:
            for k in range(11):
                ruled(g, cloth[14], x, -0.023 + k * 0.009, 0.0004, 0.103, 0.00045)
                if j == 1:
                    ruled(g, cloth[14], x - 0.051 + k * 0.0102, 0.021, 0.0004, 0.00055, 0.094)
                    h = rng.uniform(0.017, 0.086)
                    ruled(g, cloth[1 if k % 3 == 0 else 2], x - 0.048 + k * 0.0096, -0.023 + h / 2, 0.0011, 0.0047, h)
                elif k in (2, 7):
                    ruled(g, cloth[4], x - 0.009, -0.02 + k * 0.009, 0.0006, 0.083, 0.005)
            if j == 2:
                for k in range(42):
                    y = -0.021 + (k // 7) * 0.009
                    x0 = x - 0.05 + (k % 7) * 0.012
                    ruled(g, ink, x0, y, 0.0008, 0.009, 0.001)
                    ruled(g, ink, x0 + 0.002, y + 0.0014, 0.0008, 0.003, 0.0008)

    def warp(x, y, z):
        s = abs(x) / 0.165
        # The spine and printed leaves bow upward, the bottom layer hugs its board.
        thickness = 1 + min(0, z / 0.021)
        return x, y, z + 0.026 + 0.068 * s * (1 - s) * thickness

    g.v[start:] = [warp(x, y, z) for x, y, z in g.v[start:]]
    g.box(cover, 0, 0, 0.015, 0.006, 0.26, 0.03)
    g.box(cloth[1], 0.001, -0.063, 0.0305, 0.006, 0.132, 0.0008)
    g.rod(cloth[1], (0.001, -0.128, 0.0305), (0.005, -0.149, 0.001), 0.002, 6)
    _pencil(g, 0.228, -0.037, 0, 1.296)
    g.box(leaves, -0.239, 0.022, 0.003, 0.104, 0.139, 0.006, -0.04)
    g.box(cloth[4], -0.239, 0.022, 0.0062, 0.099, 0.134, 0.0004, -0.04)
    _print(g, ink, ["GARDEN", "800 M", "REVISE"][j], -0.239, 0.06, 0.0066, 0.011)
    for k, task in enumerate(
        [("LEAVES", "BUDS", "PETALS"), ("WARM UP", "LAPS", "TIME"), ("PLAN", "DRAFT", "CHECK")][j]
    ):
        y = 0.026 - k * 0.019
        _print(g, ink, task, -0.231, y, 0.0066, 0.0067)
        _quad(g, ink, -0.27, y, 0.0066, 0.009, 0.009)
        _quad(g, cloth[4], -0.27, y, 0.0067, 0.0075, 0.0075)
        if k == 0:
            g.rod(cloth[1], (-0.273, y, 0.0069), (-0.27, y - 0.003, 0.0069), 0.00068, 5)
            g.rod(cloth[1], (-0.27, y - 0.003, 0.0069), (-0.264, y + 0.006, 0.0069), 0.00068, 5)


def _tray(g):
    _board(g, cloth[0], 0, 0, 0.008, 0.433, 0.29, 0.014, 0.027)
    _board(g, maple, 0, 0, 0.015, 0.414, 0.274, 0.007, 0.023)
    g.turn(
        trim,
        0.084,
        0,
        [(0.019, 0.042), (0.024, 0.043), (0.03, 0.083), (0.033, 0.084), (0.034, 0.071), (0.029, 0.048)],
        26,
    )
    g.turn(
        trim,
        0.084,
        0,
        [(0.03, 0.029), (0.034, 0.032), (0.09, 0.042), (0.096, 0.042), (0.096, 0.039), (0.086, 0.038)],
        26,
    )
    g.turn(teak, 0.084, 0, [(0.086, 0.038), (0.087, 0.038)], 24)
    for i in range(10):

        def handle(k):
            return 0.119 + 0.025 * sin(k * pi / 10), 0, 0.066 + 0.021 * cos(k * pi / 10)

        g.rod(trim, handle(i), handle(i + 1), 0.004, 6)
    g.box(paper, -0.11, 0, 0.022, 0.128, 0.209, 0.005)
    g.rod(iron, (-0.099, -0.078, 0.029), (-0.099, 0.048, 0.029), 0.0035, 8)
    g.ell(iron, -0.099, 0.061, 0.028, 0.012, 0.019, 0.003, 10)


def _condiments(g):
    _board(g, walnut, 0, 0, 0.013, 0.323, 0.125, 0.023, 0.012)
    for i, m in enumerate([paper, teak]):
        x = 0.02 + 0.091 * i
        g.turn(m, x, 0, [(0.025, 0.028), (0.029, 0.03), (0.093, 0.03), (0.125, 0.02)], 12, smooth=False)
        g.turn(iron, x, 0, [(0.124, 0.021), (0.14, 0.022), (0.145, 0.017)], 16)
        for k in range(5):
            g.turn(ink, x + 0.01 * cos(tau * k / 5), 0.01 * sin(tau * k / 5), [(0.145, 0.0016), (0.146, 0.0016)], 6)
    _board(g, oak, -0.087, 0, 0.078, 0.12, 0.061, 0.11)
    for i in range(7):
        g.box(paper, -0.087, i * 0.006 - 0.018, 0.143 + i * 0.002, 0.104, 0.004, 0.086, 0.04 * sin(i))
