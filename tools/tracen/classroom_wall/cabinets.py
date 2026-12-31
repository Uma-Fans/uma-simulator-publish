"""Certificates, lockers, volumes and glazed display cases."""

from math import cos, pi, sin
from random import Random

from classroom_wall.profiles import (
    _band,
    _curve,
    _octagon,
    beech,
    black,
    blue,
    chrome,
    edge,
    gilt,
    glass,
    green,
    honey,
    indigo,
    ink,
    lime,
    lime_edge,
    mist,
    mount,
    navy,
    paper,
    pewter,
    shadow,
    sky,
    steel,
    stile,
    vermilion,
    violet,
    walnut,
)
from craft import Mesh


def _tablet(press):
    g = Mesh()
    # Compound frame and recessed velvet mount. The upper stile rests on the chair rail.
    g.box(walnut, 0, -0.005, 3.472, 4.212, 0.107, 0.683)
    _band(g, beech, 0, 3.472, 4.214, 0.688, 0.101, 0.059, 0.072)
    _band(g, honey, 0, 3.472, 4.19, 0.667, 0.106, 0.022, 0.017)
    _band(g, gilt, 0, 3.472, 4.091, 0.57, 0.105, 0.031, 0.014)
    g.box(mount, 0, -0.069, 3.472, 4.09, 0.028, 0.568)
    _band(g, chrome, 0, 3.472, 3.839, 0.377, 0.089, 0.007, 0.012)
    g.box(paper, 0, -0.0818, 3.472, 3.819, 0.005, 0.359)
    press.imprint(g, ink, "Eclipse first, the rest nowhere.", 0, 0.0846, 3.472, 3.586, 0.236, face="en")
    for side in (-1, 1):
        for up in (-1, 1):
            g.ell(honey, 2.058 * side, -0.1036, 3.472 + up * 0.299, 0.011, 0.006, 0.011, 8)
    return g


def _diploma(press, event, award, praise, date):
    """A Mincho commendation with gilded corner cartouches and a vermilion seal."""
    g = Mesh()
    h = 0.522
    w = 0.916
    g.box(walnut, 0, -0.014, h / 2, w, 0.068, h)
    g.box(stile, 0, 0.031, h / 2, w - 0.14, 0.092, h - 0.116)
    _band(g, stile, 0, h / 2, w, h, 0.074, 0.046, 0.047)
    _band(g, edge, 0, h / 2, w - 0.021, h - 0.021, 0.079, 0.014, 0.012)
    _band(g, gilt, 0, h / 2, w - 0.086, h - 0.086, 0.065, 0.012, 0.009)
    g.box(paper, 0, -0.051, h / 2, w - 0.091, 0.01, h - 0.091)
    _band(g, gilt, 0, h / 2, w - 0.144, h - 0.144, 0.057, 0.00092, 0.008)
    _band(g, honey, 0, h / 2, w - 0.17, h - 0.17, 0.0574, 0.00084, 0.003)
    for s in (-1, 1):
        for p in (-1, 1):
            for i in range(5):
                x = s * (0.357 - 0.0231 * i)
                z = 0.261 + p * (0.156 + 0.006 * sin(1.31 * i))
                g.ell(gilt, x, -0.0574, z, 0.016, 0.001, 0.007, 7)
                g.ell(gilt, 0.36 * s, -0.0574, 0.261 + p * (0.152 - 0.015 * i), 0.006, 0.001, 0.009, 7)
    for col, line in enumerate(
        (
            "表彰状",
            event,
            award,
            "日頃の努力と",
            praise,
            "ここに称えます",
            date,
            "トレセン学園",
            "生徒会",
        )
    ):
        dh = 0.06 if col == 0 else 0.035
        x = 0.28 - col * 0.069
        for i, char in enumerate(line):
            z = 0.261 + dh * (0.5 * (len(line) - 1) - i)
            press.imprint(g, ink, char, x, 0.0573, z, dh * 0.81, dh * 0.847, face="formal")
    g.box(vermilion, -0.304, -0.0576, 0.144, 0.054, 0.001, 0.053)
    press.imprint(g, paper, "印", -0.304, 0.0583, 0.144, 0.036, 0.035)
    return g


def _locker_pull(g, x, z):
    """A bent pull with a pair of flared feet and room for a finger behind."""
    path = (
        (-0.511, -0.056, 0.010, -1, 0),
        (-0.536, -0.056, 0.006, -0.707, 0.707),
        (-0.544, -0.047, 0.006, 0, 1),
        (-0.544, 0.047, 0.006, 0, 1),
        (-0.536, 0.056, 0.006, 0.707, 0.707),
        (-0.511, 0.056, 0.010, 1, 0),
    )
    section = [(cos(i * pi / 4), sin(i * pi / 4)) for i in range(8)]
    points = [
        (x + r * a, y + r * b * dz, z + h - r * b * dy)
        for y, h, r, dy, dz in path for a, b in section
    ]
    faces = [
        (k + i, k + (i + 1) % 8, k + (i + 1) % 8 + 8, k + i + 8)
        for k in range(0, len(points) - 8, 8) for i in range(8)
    ]
    g.add(chrome, points, faces, smooth=True)


def _escutcheon(g, x, z):
    # Concentric returns share their edges. Only the lock barrel needs a disc.
    section = [(cos(i * pi / 6), sin(i * pi / 6)) for i in range(12)]

    def ring(depth, radius):
        return [(x + radius * a, -depth, z + radius * b) for a, b in section]

    last = ring(0.511, 0.029)
    for material, depth, radius in (
        (pewter, 0.515, 0.028), (chrome, 0.518, 0.023),
        (chrome, 0.518, 0.015), (black, 0.516, 0.013), (pewter, 0.520, 0.012),
    ):
        edge = ring(depth, radius)
        g.add(material, last + edge, [(i, (i + 1) % 12, (i + 1) % 12 + 12, i + 12) for i in range(12)], smooth=True)
        last = edge
    g.add(pewter, last, [tuple(range(12))])
    g.add(black, [(x + u, -0.5205, z + h) for u, h in (
        (-0.003, -0.009), (0.003, -0.009), (0.002, 0.008), (-0.002, 0.008)
    )], [(0, 1, 2, 3)])


def _locker_bank():
    """Two rows of sixteen powder-coated doors captured in a walnut carcass."""
    timber = Mesh()
    hardware = Mesh()
    a, b = -3.668, 2.771
    pitch = (b - a) / 16
    timber.slab(shadow, a, b, -0.445, -0.024, 0.066, 1.298)
    timber.slab(walnut, a + 0.028, b - 0.028, -0.498, 0.003, 0.008, 0.111)
    timber.slab(shadow, a + 0.05, b - 0.05, -0.47, -0.065, 0, 0.029)
    for z, h, wood in ((0.105, 0.043, walnut), (0.708, 0.065, walnut), (1.312, 0.053, edge)):
        timber.slab(wood, a - 0.004, b + 0.004, -0.525, -0.021, z - h / 2, z + h / 2)
    timber.slab(beech, a - 0.012, b + 0.015, -0.538, -0.021, 1.327, 1.341)
    for i in range(17):
        x = a + pitch * i
        timber.box(stile, x, -0.457, 0.705, 0.031, 0.115, 1.187)
    for j, z in enumerate([0.398, 1.012]):
        for i in range(16):
            x = a + pitch * (i + 0.5)
            timber.box(lime_edge, x, -0.481, z, pitch - 0.041, 0.048, 0.535)
            timber.box(lime, x, -0.504, z, pitch - 0.049, 0.014, 0.528)
            _escutcheon(hardware, x - 0.112, z)
            _locker_pull(hardware, x - 0.046, z)
            for d in [-0.188, 0.188]:
                hardware.rod(
                    honey, (x + 0.171, -0.512, z + d - 0.018), (x + 0.171, -0.512, z + d + 0.018), 0.0044, 6
                )
    return timber, hardware


def _cabinet():
    """Painted steel doors, pressed ventilators, recessed catches, pail and bail."""
    shell = Mesh()
    small = Mesh()
    a, b = -5.173, -3.706
    shell.slab(pewter, a + 0.038, b - 0.038, -0.55, 0.001, 0.0, 0.122)
    shell.slab(steel, a, b, -0.569, 0.011, 0.077, 2.324)
    shell.slab(steel, a - 0.009, b + 0.009, -0.627, 0.012, 2.323, 2.359)
    shell.slab(pewter, a + 0.019, b - 0.019, -0.581, -0.544, 0.118, 2.302)
    for side in (-1, 1):
        x = (a + b) * 0.5 + side * 0.352
        shell.box(steel, x, -0.587, 1.209, 0.691, 0.047, 2.162)
        for height in (1.966, 0.265):
            for j in range(4):
                z = height + 0.047 * j
                small.box(pewter, x, -0.612, z, 0.332, 0.012, 0.033)
                cross = [
                    (x, last, z + dh)
                    for last, dh in [
                        (-0.611, 0.024),
                        (-0.626, 0.021),
                        (-0.63, 0.011),
                        (-0.636, -0.004),
                        (-0.634, -0.007),
                    ]
                ]
                pts = []
                for k in (-1, 1):
                    pts += [(u + k * 0.163, v, w) for u, v, w in cross]
                small.add(
                    steel,
                    pts,
                    [
                        (0, 1, 6, 5),
                        (1, 2, 7, 6),
                        (2, 3, 8, 7),
                        (3, 4, 9, 8),
                        (0, 4, 3, 2, 1),
                        (5, 6, 7, 8, 9),
                    ],
                )
        px = x - side * 0.29
        shell.box(chrome, px, -0.62, 1.217, 0.056, 0.022, 0.248)
        shell.box(pewter, px, -0.634, 1.219, 0.035, 0.013, 0.211)
        shell.box(steel, px + side * 0.012, -0.643, 1.216, 0.017, 0.014, 0.221)
        small.rod(black, (px, -0.611, 1.426), (px, -0.626, 1.426), 0.016)
        for h in (0.236, 1.144, 2.012):
            small.rod(steel, (x + side * 0.35, -0.604, h), (x + side * 0.35, -0.604, h + 0.088), 0.008)
    x, y = -4.083, -0.348
    small.turn(
        sky,
        x,
        y,
        [
            (2.361, 0.154),
            (2.373, 0.159),
            (2.382, 0.155),
            (2.639, 0.195),
            (2.659, 0.208),
            (2.674, 0.204),
            (2.674, 0.189),
            (2.659, 0.185),
            (2.382, 0.149),
        ],
        48,
    )
    small.turn(blue, x, y, [(2.635, 0.198), (2.645, 0.202), (2.649, 0.198)], 48)
    for s in (-1, 1):
        small.rod(pewter, (x + 0.167 * s, y, 2.613), (x + 0.199 * s, y, 2.613), 0.016, 9)
    _curve(
        small,
        pewter,
        [
            (x + 0.206 * cos(t * pi / 28), y - 0.184 * sin(t * pi / 28), 2.614 - 0.113 * sin(t * pi / 28))
            for t in range(29)
        ],
        0.005,
        8,
    )
    small.rod(navy, (x - 0.053, y - 0.177, 2.505), (x + 0.053, y - 0.177, 2.505), 0.009)
    return shell, small


def _volumes(press):
    g = Mesh()
    rng = Random(294)
    left = -3.654
    colors = [navy, mist, violet, blue, indigo, green, sky, navy]
    for i, m in enumerate(colors):
        w = rng.uniform(0.045, 0.082)
        x = left + w / 2
        left += w + 0.006
        front = 0.394 + rng.uniform(-0.012, 0.015)
        h = rng.uniform(0.344, 0.434)
        if i == 0:
            h = 0.308
        g.box(paper, x, -front + 0.138, 1.348 + 0.48 * h, w - 0.008, 0.238, 0.958 * h)
        for s in (-1, 1):
            g.box(m, x + s * (w / 2 - 0.0025), -front + 0.134, 1.341 + 0.5 * h, 0.005, 0.269, h)
        g.box(m, x, -front + 0.004, 1.341 + h * 0.5, w - 0.003, 0.018, h)
        g.rod(m, (x, -front + 0.01, 1.341), (x, -front + 0.01, 1.341 + h), w * 0.491, 12)
        # A flat pasted label bridges the spine ribs.
        label = front - 0.01 + w * 0.49
        g.box(paper, x, -label, 1.341 + h - 0.105, w * 0.744, 0.007, 0.156)
        for n in (0.047, 0.077):
            g.box(gilt, x, -label, 1.341 + n, w * 0.733, 0.007, 0.004)
        for j, char in enumerate(
            ("学級誌", "練習帳", "年間記録", "広報", "用具", "名簿", "行事録", "日誌")[i]
        ):
            press.imprint(g, ink, char, x, label + 0.0039, 1.341 + h - 0.068 - j * 0.028, 0.019, 0.021)
    return g


def _display_trim(g, press, x, inscription):
    """Fine gilt glazing bead, brass shelf consoles and a readable cartouche."""
    _band(g, gilt, x, 1.085, 0.808, 0.652, 0.595, 0.022, 0.011, cut=0.066)
    for sign in (-1, 1):
        # Angle brackets under the crown, behind the inner reveal.
        u = x + sign * 0.397
        g.box(chrome, u, -0.293, 1.448, 0.067, 0.453, 0.03)
        g.box(chrome, u, -0.102, 1.379, 0.063, 0.04, 0.114)
        g.rod(gilt, (u, -0.116, 1.332), (u, -0.36, 1.438), 0.013, 8, flat_caps=True)
    g.polygon(shadow, _octagon(x, 0.373, 0.365, 0.112, 0.026), -0.595, 0.012)
    g.polygon(gilt, _octagon(x, 0.373, 0.346, 0.096, 0.021), -0.604, 0.006)
    press.imprint(g, shadow, inscription, x, 0.608, 0.373, 0.187, 0.051)
    for u in (x - 0.142, x + 0.142):
        g.rod(chrome, (u, -0.607, 0.373), (u, -0.611, 0.373), 0.009, 8, 0.006, flat_caps=True)


def _prize_case(press):
    """Walnut stiles, raised lower panels and two clear sliding upper leaves."""
    wood, fittings = Mesh(), Mesh()
    a, b = 2.836, 4.864
    x = (a + b) / 2
    wood.slab(stile, a, b, -0.087, -0.012, 0.041, 1.517)
    wood.slab(walnut, a - 0.039, b + 0.039, -0.592, -0.017, 0.025, 0.113)
    wood.slab(shadow, a + 0.023, b - 0.023, -0.532, -0.019, 0, 0.042)
    wood.slab(shadow, a, b, -0.538, -0.087, 0.118, 0.634)
    for z, w, d, h, matl in [
        (0.114, 2.048, 0.585, 0.052, edge),
        (0.6495, 2.027, 0.585, 0.067, walnut),
        (0.698, 2.061, 0.602, 0.03, edge),
        (1.49025, 2.054, 0.578, 0.0545, stile),
        (1.52725, 2.101, 0.603, 0.0195, edge),
        (1.5555, 2.162, 0.646, 0.037, walnut),
        (1.587, 2.175, 0.661, 0.026, beech),
    ]:
        wood.box(matl, x, -d * 0.5, z, w, d, h)
    for xx in (a + 0.023, x, b - 0.023):
        wood.box(stile, xx, -0.289, 0.782, 0.067, 0.577, 1.362)
        wood.box(edge, xx, -0.579, 0.8, 0.061, 0.027, 1.391)
    for s in (-1, 1):
        xx = x + s * 0.492
        wood.box(walnut, xx, -0.552, 0.373, 0.903, 0.046, 0.471)
        wood.polygon(stile, _octagon(xx, 0.373, 0.712, 0.316, 0.068), -0.58, 0.021)
        _band(wood, edge, xx, 0.373, 0.787, 0.394, 0.596, 0.024, 0.026, cut=0.078)
        _band(fittings, honey, xx, 0.373, 0.731, 0.339, 0.598, 0.014, 0.007, cut=0.06)
        # Each octagonal light is set into a rectangular door.
        for p in (-1, 1):
            for q in (-1, 1):
                corners = [
                    (xx + p * u, 1.085 + q * v) for u, v in ((0.457, 0.378), (0.355, 0.378), (0.457, 0.276))
                ]
                wood.polygon(stile, corners[:: p * q], -0.555, 0.045)
        _band(wood, edge, xx, 1.085, 0.914, 0.756, 0.584, 0.057, 0.073, cut=0.095)
        _band(fittings, shadow, xx, 1.085, 0.786, 0.629, 0.588, 0.031, 0.016, cut=0.062)
        _display_trim(fittings, press, xx, "記念" if s < 0 else "優勝")
        # Single thin pane avoids double transparent ray hits in the display.
        pane = [(px, -0.549, pz) for px, pz in _octagon(xx, 1.085, 0.781, 0.62, 0.057)]
        fittings.add(glass, pane, [tuple(range(8))])
        for z in (0.343, 1.077):
            px = xx + s * 0.42
            wood.box(shadow, px, -0.591, z, 0.036, 0.016, 0.144)
            fittings.rod(chrome, (px, -0.613, z - 0.059), (px, -0.613, z + 0.059), 0.007, 10)
            for d in (-0.058, 0.058):
                fittings.rod(chrome, (px, -0.583, z + d), (px, -0.614, z + d), 0.009)
    return wood, fittings
