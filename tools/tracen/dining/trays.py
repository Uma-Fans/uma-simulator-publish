"""Lunch trays and matching servings for each table."""

from math import cos, pi, sin, tau

from craft import Mesh, gold, instance
from dining import commons
from dining.settings import (
    band,
    bbq,
    blue,
    china,
    cream,
    cup,
    curry,
    garden,
    glaze,
    golden,
    greens,
    japan,
    lacquer,
    linen,
    miso,
    parsley,
    peach,
    plum,
    red,
    rice,
    rng,
    sakura,
    salmon,
    saucer,
    setting,
    soft,
    squash,
    tea,
    timber,
    yuzu,
)


def donburi(g, x, y, z):
    cup(g, china, x, y, z, 0.054, 0.054, True)
    g.turn(
        rice,
        x,
        y,
        [(z + 0.04, 0.046), (z + 0.054, 0.051), (z + 0.067, 0.041), (z + 0.076, 0.029), (z + 0.078, 0.018)],
        20,
    )
    for _ in range(140):
        u = rng.random() ** 0.5
        a = tau * rng.random()
        g.ell(
            rice if rng.random() > 0.07 else japan,
            x + 0.047 * u * cos(a),
            y + 0.047 * u * sin(a),
            z + 0.078 - 0.017 * u**3,
            0.0022,
            0.0034,
            0.0029,
            5,
        )
    g.ell(red, x + 0.005, y, z + 0.08, 0.011, 0.011, 0.008, 8)


def soup(g, x, y, z):
    cup(g, japan, x, y, z, 0.053, 0.055)
    band(g, lacquer, x, y, [(z + 0.04, 0.046), (z + 0.056, 0.051), (z + 0.056, 0.048), (z + 0.044, 0.046)], 24)
    g.turn(miso, x, y, [(z + 0.041, 0.045), (z + 0.05, 0.048)], 24)
    for i in range(4):
        a = pi * i / 2 + rng.uniform(-0.4, 0.4)
        g.box(china, x + 0.031 * cos(a), y + 0.031 * sin(a), z + 0.05, 0.015, 0.014, 0.009, a - 0.21)
    for i in range(9):
        a = tau * i / 9
        r = rng.uniform(0.006, 0.021)
        band(
            g,
            greens if i % 2 else parsley,
            x + r * cos(a),
            y + r * sin(a),
            [(z + 0.049, 0.005), (z + 0.054, 0.005), (z + 0.054, 0.003), (z + 0.049, 0.003)],
            9,
        )


def main_course(g, kind):
    saucer(g, 0, 0.014, 0.01, 0.102)
    if kind == 0:
        # Curved cut of salmon with a skin, pale fat bands and a thin lemon wheel.
        for m, levels in (
            (glaze, ((0.021, 0), (0.027, 0))),
            (salmon, ((0.026, 0), (0.049, 0), (0.051, 0.002))),
        ):
            verts = []
            for z, inset in levels:
                for j in range(13):
                    u = j / 12
                    x = -0.074 + 0.141 * u + (1 - 2 * u) * inset
                    y = -0.013 + 0.02 * u + 0.008 * sin(u * pi)
                    r = 0.012 + 0.017 * sin(0.32 + u * 2.8) - inset
                    verts.extend([(x, y - r, z), (x, y + r, z)])
                    if 0 < j < 12 and inset:
                        for k in (-1, 1):
                            g.rod(
                                glaze if j % 4 == 0 else cream,
                                (x - 0.008, y, z),
                                (x + 0.003, y + k * r, z),
                                0.0009,
                                5,
                            )
            # Wind the perimeter around the alternating left/right samples.
            boundary = [*range(0, 26, 2), *range(25, 0, -2)]
            top = len(verts) - 26
            sides = [
                (i + a, i + b, i + b + 26, i + a + 26)
                for i in range(0, top, 26)
                for a, b in zip(boundary, boundary[1:] + boundary[:1])
            ]
            bottom = [(i, i + 1, i + 3, i + 2) for i in range(0, 24, 2)]
            upper = [(i, i + 2, i + 3, i + 1) for i in range(top, top + 24, 2)]
            start = len(g.f)
            g.add(m, verts, sides + bottom + upper)
            if m == salmon:
                g.smooth.extend(range(start, start + len(sides)))
        for r, z, m in ((0.022, 0.056, yuzu), (0.02, 0.0567, china), (0.018, 0.057, cream)):
            g.turn(m, 0.036, 0.011, [(0.051, r), (z, r)], 20)
        for i in range(8):
            a = i * pi / 4
            g.rod(china, (0.036, 0.011, 0.057), (0.036 + 0.018 * cos(a), 0.011 + 0.018 * sin(a), 0.057), 0.0008, 4)
        garden(g, -0.024, 0.064, 0.021, 15)
        for i in range(6):
            g.ell((greens, squash, red)[i % 3], 0.018 + i * 0.009, -0.034 + 0.002 * i, 0.03, 0.008, 0.014, 0.01, 8)
        for i in range(6):
            g.ell(parsley, 0.022 + i * 0.004, 0.052, 0.022, 0.005, 0.002, 0.001, 6)
    elif kind == 1:
        g.turn(curry, 0, 0.014, [(0.02, 0.076), (0.029, 0.082), (0.033, 0.074)], 30)
        g.ell(rice, -0.033, 0.014, 0.033, 0.044, 0.06, 0.03, 14)
        for i in range(15):
            x, y = rng.uniform(0.012, 0.061), rng.uniform(-0.032, 0.055)
            g.box((squash, cream, glaze, greens)[i % 4], x, y, 0.035, 0.015, 0.015, 0.011, i)
        for i in range(12):
            g.ell(parsley, rng.uniform(-0.043, -0.02), rng.uniform(0, 0.029), 0.062, 0.0025, 0.002, 0.001, 5)
    else:
        for i in range(4):
            x = -0.051 + 0.028 * i
            soft(
                g,
                golden,
                x,
                -0.002,
                0.027,
                0.062,
                0.009,
                [(0.02, 0.003), (0.025, 0), (0.047, 0), (0.052, 0.005)],
                3,
            )
            for j in range(2):
                g.rod(
                    squash, (x - 0.009, -0.033, 0.03 + j * 0.008), (x + 0.009, -0.033, 0.03 + j * 0.008), 0.0015, 6
                )
        garden(g, -0.018, 0.06, 0.021, 8)
        for i in range(2):
            g.ell(red, 0.051, 0.047 - i * 0.026, 0.032, 0.012, 0.012, 0.012, 8)


def lunch(kind):
    g = Mesh()
    soft(
        g,
        bbq,
        0,
        0,
        0.435,
        0.29,
        0.025,
        [(0, 0.016), (0.004, 0.012), (0.021, 0), (0.024, 0.002), (0.024, 0.008), (0.009, 0.019)],
    )
    soft(g, timber, 0, 0, 0.405, 0.257, 0.014, [(0.008, 0.001), (0.01, 0)])
    donburi(g, -0.147, -0.037, 0.01)
    soup(g, -0.146, 0.074, 0.01)
    cup(g, china, 0.151, 0.074, 0.01, 0.038, 0.073, True)
    g.turn(tea, 0.151, 0.074, [(0.058, 0.031), (0.074, 0.034)], 22)
    cup(g, linen, 0.151, -0.037, 0.01, 0.045, 0.034)
    if kind == 1:
        garden(g, 0.151, -0.037, 0.036, 9)
    else:
        for j in range(16):
            t = tau * j / 10
            r = 0.023 if j < 10 else 0.009
            g.ell(
                (sakura, cream, peach, plum)[(kind + j % 2) % 4],
                0.151 + r * cos(t),
                -0.037 + r * sin(t),
                0.043 + rng.random() * 0.006,
                0.009,
                0.01,
                0.009,
                8,
            )
    main_course(g, kind)
    soft(g, blue, -0.077, -0.106, 0.026, 0.035, 0.006, [(0.01, 0.002), (0.019, 0)], 3)
    for sign in (-1, 1):
        y = -0.106 + sign * 0.005
        g.rod(japan, (-0.114, y, 0.023), (0.114, y, 0.014), 0.0026, 8, 0.0037)
        for x in (0.071, 0.077, 0.094):
            g.rod(gold, (x, y, 0.016), (x + 0.003, y, 0.016), 0.0038, 8)
    return g


plates = {}


def serve(kind, pos, a=0, scale=1):
    name = ("Grilled salmon • lemon and ume", "Vegetable curry • salad", "Rolled omelette • fruit")[kind]
    if kind not in plates:
        o = plates[kind] = lunch(kind).finish(name, setting, pos, a)
        o.scale = (scale, scale, scale)
    else:
        instance(plates[kind], name, pos, a, scale=(scale,) * 3)


def east_meals():
    site = commons.site
    for i, (x, y) in enumerate(commons.round_tables):
        if i < 3 or i % 4 == 1 or x in (4.256,):
            continue
        for side in (1, -1):
            if (y > -2 and side > 0) or (y < -2 and i % 3 and side < 0):
                continue
            serve((i + side) % 3, site(x, y + 0.347 * side, 0.773), side * pi / 2)
    for i, x in enumerate(commons.banquets):
        for j, dx in enumerate((-0.956, -0.32, 0.32, 0.956)):
            for side in (1, -1):
                if (2 * i + j + side) % 4 < 2:
                    serve((i + j + side) % 3, site(x + dx, 1.622 + 0.319 * side, 0.778 + commons.H), side * pi / 2)
    for i in (0, 3, 5):
        a = i // 2 * pi / 2 + (-0.245 if i % 2 else 0.245)
        serve(i % 3, site(commons.X + 0.954 * cos(a), commons.Y + 0.954 * sin(a), commons.H + 1.031), a, 0.88)
