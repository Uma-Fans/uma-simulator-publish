"""Equipment, notice boards and lighting used in several workshops."""

from math import cos, pi, sin
from random import Random

from craft import bronze, iron, ivory, navy, sill, teak, tile, trim
from joinery import ash, chrome
from mathutils import Vector
from pavilions import west_fixtures as f
from pavilions.structure import COLORS, LOW, STORY, VELVET, screen, terra, turquoise
from teaching import reading_room


def rests(g):
    g.box(tile, 0, 0, 0.042, 3.559, 1.73, 0.087)
    for s in (-1, 1):
        g.box(ash, s * 1.427, 0, 1.262, 0.111, 0.111, 2.454)
        g.box(teak, s * 1.427, 0, 2.557, 0.122, 1.76, 0.137)
        g.box(iron, s * 1.427, 0, 0.205, 0.144, 0.144, 0.251)
    for i in range(11):
        g.box(ash, 0, 0.167 * (i - 5), 2.658, 3.657, 0.094, 0.085)
    g.box(f.verdigris, 0, 0, 2.721, 3.711, 1.878, 0.039)


def foliage_tray(g, tall):
    rng = Random(72 + tall)
    g.box(teak, 0, 0, 0.068, 1.718, 0.675, 0.129)
    g.box(ash, 0, 0, 0.139, 1.731, 0.697, 0.034)
    g.box(teak, 0, 0, 0.159, 1.679, 0.631, 0.012)
    # Flower heads have individual ray florets around a contrasting centre.
    for i in range(15):
        x = (i % 5 - 2) * 0.298 + rng.uniform(-0.042, 0.042)
        y = (i // 5 - 1) * 0.201
        h = rng.uniform(0.392, 0.676) + tall * 0.18
        tip = (x + rng.uniform(-0.06, 0.06), y + 0.082, h)
        g.rod(f.moss, (x, y, 0.156), tip, 0.006, 6)
        for j in range(6):
            a = j * 2.39 + i
            v = Vector((cos(a), sin(a), 0.456)) * 0.126
            n = Vector((-sin(a), cos(a), 0.196)) * 0.041
            p = Vector((x, y, 0.183)).lerp(Vector(tip), j / 8)
            g.add(
                f.leaf if i % 2 else f.moss,
                [p, p + v * 0.56 - n, p + v, p + v * 0.56 + n, p + v * 0.51 + Vector((0, 0, 0.032))],
                [(r, (r + 1) % 4, 4) for r in range(4)],
            )
        x, y, z = tip
        m = [f.sun, f.blossom, trim, f.peach][(tall + i // 4) % 4]
        for j in range(8):
            a = j * pi / 4
            g.ell(m, x + 0.023 * cos(a), y - 0.011 + 0.009 * sin(a), z + 0.024 * sin(a), 0.017, 0.015, 0.019, 4)
        g.ell(f.sun, x, y - 0.028, z, 0.021, 0.009, 0.019, 6)


def articulated_lamp(g):
    g.turn(f.satin, 0, 0, [(0, 0.087), (0.013, 0.098), (0.021, 0.092), (0.035, 0.066)], 16)
    g.rod(chrome, (0, 0, 0.021), (-0.061, 0.075, 0.237), 0.012)
    g.rod(chrome, (-0.061, 0.075, 0.237), (0.151, 0.017, 0.364), 0.012)
    for p in [(-0.061, 0.075, 0.237), (0.151, 0.017, 0.364)]:
        g.ell(iron, *p, 0.021, 0.021, 0.021, 8)
    g.turn(f.blue, 0.151, 0.017, [(0.265, 0.092), (0.301, 0.082), (0.347, 0.036), (0.364, 0.027)], 16)
    g.turn(f.glow, 0.151, 0.017, [(0.262, 0.08), (0.266, 0.08)], 14)


def screen_station(g, variant):
    g.rounded(iron, 0, 0.202, 0.011, 0.386, 0.23, 0.022, 0.042, 0.006)
    g.box(chrome, 0, 0.207, 0.137, 0.078, 0.059, 0.254)
    g.rounded(f.rubber, 0, 0.196, 0.321, 0.677, 0.041, 0.401, 0.015, 0.006)
    # Back casing, ventilation, power indicator and desk leads.
    g.rounded(iron, 0, 0.228, 0.317, 0.433, 0.047, 0.242, 0.021, 0.005)
    for j in range(22):
        x = (j - 10.5) * 0.017
        g.box(sill, x, 0.252, 0.391, 0.007, 0.004, 0.046)
    for i in range(4):
        g.box(sill, 0.193 + 0.021 * i, 0.173, 0.135, 0.013, 0.007, 0.004)
    g.box(turquoise, 0.293, 0.173, 0.135, 0.013, 0.007, 0.004)
    g.pipe(
        f.rubber,
        [
            (0.112, 0.246, 0.213),
            (0.124, 0.286, 0.179),
            (0.121, 0.298, 0.042),
            (0.152, 0.343, 0.006),
            (0.201, 0.349, 0.006),
            (0.262, 0.339, 0.005),
            (0.267, 0.302, 0.005),
            (0.228, 0.273, 0.005),
            (0.197, 0.263, 0.005),
            (0.184, 0.234, 0.012),
        ],
        0.004,
        7,
    )
    g.pipe(
        f.rubber,
        [
            (-0.13, -0.081, 0.01),
            (-0.139, -0.031, 0.008),
            (-0.107, 0.007, 0.006),
            (-0.078, 0.041, 0.005),
            (-0.071, 0.112, 0.034),
            (-0.071, 0.232, 0.195),
            (-0.071, 0.232, 0.227),
        ],
        0.003,
        6,
    )
    g.box(screen, 0, 0.174, 0.326, 0.643, 0.007, 0.361)
    g.box(f.satin, 0, 0.169, 0.479, 0.639, 0.001, 0.044)
    reading_room._type(g, trim, ["TIMING", "WEATHER", "AUDIO", "RESULTS"][variant], (-0.19, 0.167, 0.48), 0.019)
    for j in range(8):
        g.box(f.satin, 0, 0.17, 0.188 + 0.036 * j, 0.61, 0.001, 0.0018)
    if variant in (1, 2):
        for i in range(79):
            h = 0.028 + 0.187 * abs(sin(i * 0.29) + 0.33 * sin(i * 0.43)) * (0.71 + 0.29 * cos(i * 0.72))
            g.box(turquoise if i % 6 != 0 else f.sun, -0.292 + i * 0.0074, 0.167, 0.304, 0.0057, 0.002, h)
    else:
        for j in range(6):
            z = 0.21 + j * 0.04
            reading_room._type(g, trim, f"{j + 1:02}", (-0.257, 0.166, z), 0.018)
            w = 0.213 + j * 0.037 + 0.027 * sin(j * 7)
            g.box(turquoise if j < 4 else f.sun, w * 0.5 - 0.213, 0.167, z, w, 0.001, 0.018)
    g.rounded(sill, 0, -0.15, 0.009, 0.494, 0.163, 0.018, 0.014, 0.003)
    for j in range(5):
        for i in range(17):
            if j == 0 and 5 < i < 12:
                continue
            g.box(f.rubber if i != 16 else navy, (i - 8) * 0.028, -0.209 + j * 0.029, 0.021, 0.025, 0.026, 0.009)
    g.box(f.rubber, 0, -0.209, 0.021, 0.16, 0.026, 0.009)
    for j, row in enumerate(("ZXCVBNM", "ASDFGHJKL", "QWERTYUIOP", "1234567890")):
        for i, c in enumerate(row):
            reading_room._type(g, trim, c, ((i - 6) * 0.028, -0.18 + j * 0.029, 0.0259), 0.0089, (1, 0, 0), (0, 1, 0))
    g.ell(navy, 0.368, -0.163, 0.0235, 0.037, 0.062, 0.0235, 10)
    g.rod(chrome, (0.368, -0.184, 0.046), (0.368, -0.159, 0.046), 0.004, 6)
    g.pipe(
        iron,
        [
            (0.368, -0.113, 0.025),
            (0.382, -0.046, 0.007),
            (0.367, 0.016, 0.005),
            (0.251, 0.108, 0.006),
            (0.031, 0.218, 0.046),
        ],
        0.003,
        6,
    )


def blinds(g, idx):
    """A roller box above the sashes, fabric folds, side chains and weighted rails."""
    rng = Random(221 + idx)
    c = COLORS[idx]
    for s in (-1, 1):
        for level in (0, 1):
            h = LOW + level * STORY + 2.861
            for j in (-3, -2, -1, 0, 1, 2, 3):
                if j == 0 and s == -1 and not level:
                    continue
                x = j * 2.51
                y = s * 4.092
                g.box(trim, x, y, h, 2.045, 0.131, 0.113)
                drop = 0.043 + rng.choice([0.095, 0.152, 0.326, 0.601]) if j else 0.059
                g.box(f.canvas, x, y, h - 0.5 * drop, 1.883, 0.024, drop)
                g.box(c, x, y, h - drop, 1.912, 0.038, 0.037)
                for t in (-1, 1):
                    g.rod(iron, (x + 0.98 * t, y, h), (x + 0.98 * t, y, h - 0.633), 0.0027, 5)
                    g.ell(bronze, x + 0.98 * t, y, h - 0.636, 0.009, 0.009, 0.028, 5)
            for i in range(2):
                x = s * 5.167
                z = LOW + level * STORY + 3.174
                g.box(trim, x, 1.583 * i - 0.783, z, 7.429, 0.141, 0.067)


def room_notice(g, heading):
    # Cork display board, cream enamel weekly planner and coloured map pins.
    g.rounded(teak, 0, 0, 0, 2.256, 0.062, 1.135, 0.023, 0.007)
    g.box(terra, 0, -0.037, 0, 2.145, 0.016, 1.028)
    g.box(navy, -0.238, -0.056, 0.389, 1.502, 0.027, 0.17)
    f.label(g, trim, heading.upper(), -0.235, -0.072, 0.39, 0.094)
    g.box(ivory, -0.243, -0.065, -0.084, 1.505, 0.044, 0.659)
    f.label(g, iron, "MON    TUE    WED    THU    FRI", -0.232, -0.091, 0.143, 0.036, 1.322)
    rng = Random(heading)
    for j in range(5):
        x = (j - 2) * 0.291 - 0.241
        g.box(f.satin, x - 0.145, -0.09, -0.085, 0.003, 0.002, 0.601)
        for i in range(4):
            z = 0.043 - 0.123 * i
            if rng.random() > 0.31:
                tint = rng.choice([f.rose, navy, f.blue, f.moss])
                g.box(tint, x, -0.094, z, 0.244, 0.007, 0.079)
                f.label(g, trim, rng.choice(("08:00", "17:00", "12:35")), x, -0.1, z, 0.027, 0.126)
    for i in range(5):
        g.box(iron, -0.24, -0.091, 0.096 - i * 0.123, 1.459, 0.002, 0.003)
    for j in range(2):
        x = 0.789
        z = 0.224 - j * 0.454
        g.box(f.canvas, x, -0.056, z, 0.331, 0.021, 0.409)
        g.rod(f.rose if j else f.sun, (x, -0.066, z + 0.179), (x, -0.094, z + 0.179), 0.016)
        for i in range(9):
            g.box(
                sill,
                x - 0.014,
                -0.07,
                z + 0.111 - i * 0.029,
                0.218 if i else 0.146,
                0.001,
                0.005 if i else 0.01,
            )


def woven_rug(g):
    g.rounded(VELVET, 0, 0, 0.005, 3.238, 2.599, 0.01, 0.058, 0.003)
    for s in (-1, 1):
        for dx, w in ((0.081, 0.023), (0.129, 0.009)):
            g.box(f.canvas, 0, s * (1.299 - dx), 0.011, 3.237 - 2 * dx, w, 0.002)
            g.box(f.canvas, s * (1.619 - dx), 0, 0.011, w, 2.599 - 2 * dx, 0.002)
        for j in range(75):
            g.box(f.straw, s * 1.649, (j - 37) * 0.032, 0.004, 0.072, 0.017, 0.008)


def kit_hooks(g):
    """Wall-mounted team scarves with chainstitched numbers and fringe."""
    g.box(ash, 0, 0, 0.551, 2.672, 0.111, 0.16)
    for i, c in enumerate([navy, f.rose, f.moss, f.blue]):
        x = (i - 1.5) * 0.625
        g.pipe(chrome, [(x, -0.036, 0.519), (x, -0.157, 0.487), (x, -0.204, 0.594)], 0.016)
        pts = []
        for j in range(23):
            for k in range(13):
                u = k / 12 - 0.5
                v = j / 22
                pts.append(
                    (
                        x + u * (0.363 - 0.211 * v**3),
                        -0.162 + 0.025 * cos(u * 12 + 0.66 * v),
                        -0.519 + v * 1.084 + 0.025 * cos(u * 6),
                    )
                )
        g.add(c, pts, [(k, k + 1, k + 14, k + 13) for k in range(22 * 13) if k % 13 < 12], True)
        for j in range(11):
            u = (j - 5) * 0.032
            h = -0.519 + 0.025 * cos(u / 0.363 * 6)
            g.rod(
                f.canvas,
                (x + u, -0.162 + 0.025 * cos(u / 0.363 * 12), h),
                (x + u - 0.007, -0.16, h - 0.078),
                0.004,
                6,
            )
        g.box(f.canvas, x, -0.195, -0.168, 0.267, 0.01, 0.229)
        f.label(g, c, f"{i * 3 + 2:02}", x, -0.203, -0.17, 0.14)
