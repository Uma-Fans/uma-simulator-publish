"""Kitchen lines, warmers and serving counters."""

from math import cos, pi, sin, tau

from craft import Mesh, gold, instance, iron, lamp, oak, sage, teak, trim
from dining import commons
from dining.settings import (
    ash,
    bbq,
    blue,
    bronze,
    china,
    cream,
    cup,
    curry,
    enamel,
    garden,
    glaze,
    green,
    greens,
    japan,
    passage,
    red,
    rice,
    rng,
    salmon,
    silver,
    soft,
    squash,
    timber,
    west,
)
from joinery import Form, arc_rect
from teaching.rooms import lit, steel, text


def pull(g, m, x, y, z, half, r):
    # A single swept handle with two tangent elbows, no internal end discs.
    neck = [(half, 0), (half, -0.031), (half - 0.005, -0.045), (half - 0.019, -0.052)]
    path = [(-u, v) for u, v in neck] + list(reversed(neck))
    g.pipe(m, [(x + u, y + v, z) for u, v in path], r, 8)


def stockpot(g, x, y, z, r):
    g.turn(steel, x, y, [(z, 0.88 * r), (z + 0.014, r), (z + 0.262, r), (z + 0.275, 1.02 * r)],
           24, caps=(True, False), flat_caps=True)
    g.turn(silver, x, y, [(z + 0.275, 1.02 * r), (z + 0.278, 1.038 * r), (z + 0.291, r),
                          (z + 0.32, 0.35 * r)], 24, caps=(False, True), flat_caps=True)
    g.turn(enamel, x, y, [(z + 0.32, 0.024), (z + 0.333, 0.028), (z + 0.348, 0.053),
                          (z + 0.352, 0.05)], 12, flat_caps=True, caps=(False, True))
    for sign in (-1, 1):
        path = [(r - 0.01, -0.061, 0.211), (r + 0.047, -0.061, 0.232), (r + 0.065, -0.048, 0.24)]
        path += [(u, -v, h) for u, v, h in reversed(path)]
        g.pipe(enamel, [(x + sign * u, y + v, z + h) for u, v, h in path], 0.016, 8)


def kitchen_unit(bake):
    """Stainless bench with an inset basin, two ovens and a raised ventilator."""
    g = Form()
    g.box(enamel, 0, 0, 0.077, 3.286, 0.649, 0.154)
    g.box(steel, 0, 0, 0.457, 3.36, 0.738, 0.724)
    for j in range(4):
        x = (j - 1.5) * 0.819
        g.box(silver, x, -0.372, 0.459, 0.802, 0.038, 0.678)
        if j < 2:
            for k in range(3):
                z = 0.241 + 0.219 * k
                g.box(steel, x, -0.396, z, 0.794, 0.021, 0.207)
                pull(g, silver, x, -0.405, z + 0.053, 0.183, 0.012)
        else:
            g.box(enamel, x, -0.399, 0.418, 0.741, 0.027, 0.54)
            g.box(iron, x, -0.413, 0.383, 0.645, 0.02, 0.358)
            for k in range(3):
                g.box(silver, x, -0.426, 0.263 + 0.105 * k, 0.571, 0.018, 0.008)
            for k in range(4):
                u = x + 0.134 * (k - 1.5)
                g.rod(silver, (u, -0.389, 0.738), (u, -0.405, 0.738), 0.039, 16)
                for t in range(7):
                    a = pi * (t - 3) / 5
                    # Painted dial marks sit on the stainless face.
                    g.add(enamel, [(u + r * sin(a + da), -0.3915, 0.738 + r * cos(a + da))
                                   for r, da in ((0.044, -0.04), (0.044, 0.04), (0.052, 0.04), (0.052, -0.04))],
                          [(0, 1, 2, 3)])
                g.rod(enamel, (u, -0.387, 0.738), (u, -0.445, 0.738), 0.031, 14)
                g.box(cream, u, -0.448, 0.751, 0.004, 0.006, 0.022)
            pull(g, steel, x, -0.411, 0.614, 0.301, 0.016)
            g.rod(red, (x + 0.319, -0.387, 0.739), (x + 0.319, -0.41, 0.739), 0.013)
    # A sloped draining board, rim, dark sink bottom and a gooseneck tap.
    for a, b, d, e in (
        (-1.719, -1.56, -0.413, 0.413),
        (-0.936, 1.719, -0.413, 0.413),
        (-1.56, -0.936, -0.413, -0.279),
        (-1.56, -0.936, 0.225, 0.413),
    ):
        g.slab(silver, a, b, d, e, 0.812, 0.906)
    g.box(enamel, -1.248, -0.027, 0.82, 0.624, 0.504, 0.009)
    g.turn(steel, -1.28, 0, [(0.822, 0.055), (0.83, 0.055)], 14)
    for k in range(8):
        a = tau * k / 8
        g.turn(enamel, -1.28 + 0.036 * cos(a), 0.036 * sin(a), [(0.829, 0.007), (0.831, 0.007)], 7)
    for side in (-1, 1):
        g.box(steel, -1.248 + 0.312 * side, -0.027, 0.906, 0.027, 0.534, 0.013)
        g.box(steel, -1.248, -0.027 + 0.252 * side, 0.906, 0.607, 0.027, 0.013)
    g.box(steel, 0, 0.386, 0.984, 3.41, 0.05, 0.156)
    for k in range(9):
        g.box(steel, -0.893 + k * 0.054, -0.013, 0.909, 0.025, 0.535, 0.008)
    g.turn(steel, -1.244, 0.281, [(0.903, 0.059), (0.921, 0.053), (0.937, 0.024), (1.156, 0.021)])
    arc = [pi * j / 12 for j in range(13)]
    g.pipe(steel, [(-1.244, 0.15 + 0.131 * cos(a), 1.156 + 0.131 * sin(a)) for a in arc], 0.021, 12)
    g.turn(steel, -1.244, 0.019, [(1.097, 0.027), (1.162, 0.024)])
    for s in (-1, 1):
        g.turn(steel, -1.244 + 0.157 * s, 0.288, [(0.906, 0.031), (0.98, 0.026)])
        g.rod(blue if s > 0 else red, (-1.244 + 0.157 * s, 0.288, 0.97), (-1.244 + 0.227 * s, 0.288, 0.97), 0.014)
    for j in range(7):
        cup(g, china, -0.159, -0.095, 0.906 + j * 0.018, 0.143, 0.058)
    for i in range(2):
        x = 0.409 + i * 0.819
        if bake:
            soft(g, bbq, x, 0, 0.697, 0.522, 0.034, [(0.906, 0.01), (0.924, 0), (0.932, 0.008)])
            for j in range(6):
                u = x + (j % 3 - 1) * 0.201
                v = (j // 3 - 0.5) * 0.233
                g.ell(timber, u, v, 0.989, 0.091, 0.086, 0.068, 12)
                # Slashes follow the dome instead of disappearing into the loaf.
                for k in range(3):
                    line = []
                    for q in range(7):
                        dx = 0.05 * (q - 3) / 3
                        dy = (k - 1) * 0.024 - dx * 0.27
                        dz = 0.067 * (1 - (dx / 0.091) ** 2 - (dy / 0.086) ** 2) ** 0.5
                        line.append((u + dx, v + dy, 0.988 + dz))
                    g.pipe(cream, line, 0.004, 6)
        else:
            g.turn(enamel, x, 0, [(0.906, 0.249), (0.93, 0.249)], 32)
            stockpot(g, x, 0, 0.93, 0.21)
    # Ventilator with filter baffles and inset work lights.
    g.frustum(steel, 0.836, 0.015, 2.039, 2.358, 1.81, 0.967, 1.66, 0.568)
    g.box(silver, 0.836, 0.015, 2.005, 1.836, 0.99, 0.107)
    for i in range(18):
        g.box(enamel, 0.836 + (i - 8.5) * 0.094, 0.072, 1.948, 0.047, 0.538, 0.013)
    for x in (0.419, 1.253):
        g.box(lit, x, -0.356, 1.945, 0.668, 0.082, 0.017)
        g.box(steel, x, 0.187, 3.067, 0.431, 0.253, 1.45)
    return g


def production():
    for bake in (False, True):
        title = "Bakery   /   glazed buns and ovens" if bake else "Stove   /   stock pots and wash sink"
        x = -54.56 if bake else -47.44
        model = kitchen_unit(bake).finish(title, passage, (x, 83.096, 0.12), bevel=0.0045)
        # One highlight along the folded sheet steel. The handles, tap and
        # bread scoring already have curved sections.
        model.modifiers["Edge highlights"].segments = 1
        xx = 13.418 if bake else -12.067
        pos = commons.site(xx, 4.87, commons.H)
        instance(model, title, pos, -pi / 2, commons.kitchen)
        # The kitchen floor rises by H in the east lodge. Fit each pair of
        # ducts to its own ceiling, retaining one linked appliance mesh.
        for origin, angle, group in (((x, 83.096, 0.12), 0, passage), (pos, -pi / 2, commons.kitchen)):
            g = Mesh()
            top = 4.243 - origin[2]
            for u in (0.419, 1.253):
                g.box(steel, u, 0.187, (3.77 + top) / 2, 0.458, 0.274, top - 3.77)
                # The longitudinal beam limits the flange width in the east.
                depth = 0.293 if origin[0] > 0 else 0.347
                g.box(silver, u, 0.187, top - 0.019, 0.534, depth, 0.039)
                g.box(silver, u, 0.187, 3.767, 0.477, 0.293, 0.038)
            g.finish("Extraction   /   telescoping collars", group, origin, angle, 0.003)
        lamp("Chef   /   overhead", west, (x, 82.354, 2.931), 62, 97, (1, 0.93, 0.842), 1.892, "AREA")
        lamp(
            "Chef   /   overhead",
            commons.kitchen,
            commons.site(xx, 3.994, 2.922),
            71,
            94,
            (1, 0.93, 0.842),
            1.847,
            "AREA",
        )
        short = "B A K E H O U S E" if bake else "S T O C K S"
        text(passage, short, (x + 0.836, 82.607, 2.126), 0, 0.063, enamel)
        commons.label(short, xx + 0.836, 4.378, commons.H + 2.005, 0.065, enamel)


def pan(g, kind):
    soft(
        g,
        silver,
        0,
        0,
        0.631,
        0.374,
        0.039,
        [(0, 0.025), (0.053, 0.007), (0.056, 0), (0.065, 0), (0.072, 0.013), (0.062, 0.024), (0.021, 0.029)],
    )
    if kind == 1:
        soft(g, curry, 0, 0, 0.57, 0.31, 0.033, [(0.019, 0.001), (0.061, 0)])
        for i in range(68):
            g.box(
                (cream, glaze, greens, squash)[i % 4],
                rng.uniform(-0.248, 0.25),
                rng.uniform(-0.125, 0.124),
                0.061,
                0.032,
                0.032,
                0.027,
                i,
            )
    elif kind == 2:
        for row in range(3):
            for col in range(7):
                garden(g, (col - 3) * 0.078, (row - 1) * 0.087, 0.026, 9)
    elif kind == 0:
        for j in range(10):
            soft(
                g,
                salmon,
                (j % 5 - 2) * 0.105,
                (j // 5 - 0.5) * 0.142,
                0.092,
                0.138,
                0.016,
                [(0.02, 0.009), (0.043, 0), (0.09, 0.012)],
                3,
            )
            for i in range(4):
                g.box(
                    cream,
                    (j % 5 - 2) * 0.105,
                    (j // 5 - 0.5) * 0.142 + (i - 1.5) * 0.026,
                    0.091,
                    0.071,
                    0.003,
                    0.002,
                    -0.07,
                )
    else:
        for j in range(12):
            x = (j % 4 - 1.5) * 0.129
            y = (j // 4 - 1) * 0.098
            g.ell(rice, x, y, 0.055, 0.06, 0.045, 0.042, 9)
            g.box(japan, x, y, 0.08, 0.04, 0.089, 0.032)
            g.ell(red, x, y, 0.099, 0.016, 0.016, 0.011, 7)
    # Bow the lifting handles up from the rolled rim. The spoon has an
    # actual concave bowl with a polished return and an insulated grip.
    for sign in (-1, 1):
        path = [(0.306, -0.085, 0.058), (0.328, -0.085, 0.078), (0.336, -0.073, 0.083)]
        path += [(u, -v, h) for u, v, h in reversed(path)]
        g.pipe(silver, [(sign * u, v, h) for u, v, h in path], 0.006, 8)
    bowl = [(0.081, 0.24), (0.085, 0.66), (0.095, 1), (0.097, 0.98),
            (0.097, 0.92), (0.087, 0.61), (0.084, 0.22)]
    # Leave 1 mm over the highest garnish. The clip carries the weight.
    lift = (0.012, 0, 0, 0.03)[kind]
    angles = [tau * i / 14 for i in range(14)]
    g.skin(silver, [[(0.144 + r * 0.039 * cos(a), 0.019 + r * 0.045 * sin(a), h + lift)
                     for a in angles] for h, r in bowl])
    g.rod(silver, (0.171, 0.05, 0.095 + lift), (0.295, 0.151, 0.143), 0.006, 8)
    g.rod(enamel, (0.285, 0.142, 0.14), (0.361, 0.21, 0.166), 0.01, 10, 0.013, flat_caps=True)
    g.rod(silver, (0.291, 0.162, 0.064), (0.291, 0.162, 0.131), 0.008, 8, flat_caps=True)
    g.pipe(silver, [(0.282, 0.174, 0.147), (0.282, 0.171, 0.133), (0.291, 0.162, 0.13),
                    (0.302, 0.149, 0.133), (0.304, 0.146, 0.147)], 0.005, 8)


def pass_counter():
    g = Form()

    def panel(m, x, y, z, w, depth, h, radius):
        start = len(g.v)
        g.rounded(m, 0, 0, 0, w, h, depth, radius, 0.003, 3)
        g.transform(start, lambda u, v, w: (x + u, y - w, z + v))

    for j in range(8):
        x = -51 + (j - 3.5) * 0.857
        g.box(teak, x, 79.896, 0.632, 0.832, 0.052, 0.75)
        g.box(sage, x, 79.864, 0.632, 0.774, 0.032, 0.69)
        panel(trim, x, 79.843, 0.632, 0.691, 0.021, 0.586, 0.074)
        panel(sage, x, 79.83, 0.632, 0.663, 0.018, 0.56, 0.06)
        pull(g, bronze, x, 79.824, 0.809, 0.11, 0.01)
    # Clamp both edges of each glass bank around the five existing mullions.
    for j in range(5):
        x = -51 + (j - 2) * 1.691
        for z in (1.536, 2.245):
            panel(bronze, x, 80.28, z, 0.148, 0.021, 0.076, 0.017)
            for sign in (-1, 1):
                u = x + sign * 0.051
                g.rod(steel, (u, 80.271, z), (u, 80.264, z), 0.008, 8, 0.006, flat_caps=True)
                g.box(oak, u, 80.2638, z, 0.009, 0.0008, 0.0014)
    for z, h, m in ((0.197, 0.163, teak), (1.052, 0.094, oak), (1.09, 0.017, gold)):
        g.box(m, -51, 79.873 if m != gold else 79.867, z, 7.196 if m == gold else 7.198, 0.167, h)
    for j in range(4):
        x = -51 + (j - 1.5) * 1.691
        g.box(steel, x, 80.311, 1.536, 1.679, 0.057, 0.036)
        g.box(steel, x, 80.311, 2.245, 1.679, 0.057, 0.047)
        panel(oak, x, 80.293, 2.64, 1.416, 0.049, 0.47, 0.068)
        panel(green, x, 80.258, 2.64, 1.363, 0.025, 0.423, 0.045)
        g.box(gold, x, 80.242, 2.49, 0.86, 0.008, 0.006)
        for s in (-1, 1):
            g.rod(bronze, (x + 0.531 * s, 80.286, 2.801), (x + 0.531 * s, 80.286, 3.28), 0.008, 7)
        text(passage, ("Shiozake", "Curry", "Salad", "Onigiri")[j], (x, 80.238, 2.654), 0, 0.176, cream)
        h = Form()
        pan(h, j)
        p = h.finish("Kitchen   /   four specials", passage, (x - 0.223, 80.576, 1.321))
        if j < 3:
            instance(
                p,
                "Kitchen   /   plated specials",
                commons.site(2.97 + 0.916 * j, 4.151, 1.306),
                -pi / 2,
                commons.kitchen,
            )
        lamp("Lunch   /   warmers", passage, (x, 80.69, 2.912), 27, 44, (1, 0.862, 0.712), 0.907, "AREA")
    for i in range(2):
        y = 79.699 + 0.093 * i
        g.rod(steel, (-54.59, y, 1.21), (-47.41, y, 1.21), 0.018, 12, flat_caps=True)
        for s in (-1, 1):
            x = -51 + s * 3.59
            g.rod(bronze, (x - s * 0.023, y, 1.21), (x, y, 1.21), 0.022, 12, flat_caps=True)
            g.ell(bronze, x, y, 1.21, 0.011, 0.022, 0.022, 10)
    for i in range(9):
        x = -51 + (i - 4) * 0.882
        g.rod(steel, (x, 79.67, 1.21), (x, 80.137, 1.21), 0.019)
    g.finish("Refectory   /   fluted counter and specials", passage)
    g = Form()
    for x in (-7.083, -6.435):
        # Eight nested trays. Only the bottom foot and the upper well are
        # exposed. Consecutive sidewalls share the lip's inner perimeter.
        for j in range(8):
            z = 1.306 + j * 0.021
            wood = ash if j % 2 else teak
            section = [(z, 0.014), (z + 0.015, 0.002), (z + 0.019, 0), (z + 0.021, 0.004)]
            if j == 7:
                section.extend([(z + 0.026, 0.009), (z + 0.025, 0.012), (z + 0.009, 0.019)])
            else:
                section.append((z + 0.021, 0.014))
            rings = [[(x + u, 4.122 + v, h) for u, v in arc_rect(0.474 - 2 * d, 0.337 - 2 * d,
                                                                0.035 - d, 3)] for h, d in section]
            g.skin(wood, rings, caps=False)
            if j == 0:
                g.add(wood, rings[0], [tuple(reversed(range(len(rings[0]))))])
            if j == 7:
                g.add(wood, rings[-1], [tuple(range(len(rings[-1])))])
    for a, b in ((-7.6, -5.55), (-4.95, -3.24)):
        for j in range(3):
            x = (a + b) / 2 + (j - 1) * (b - a) * 0.286
            panel(steel, x, 4.344, 1.624, 0.358, 0.015, 0.274, 0.021)
            panel(enamel, x, 4.335, 1.624, 0.341, 0.011, 0.256, 0.016)
            for k in range(4):
                g.box(steel, x, 4.326, 1.525 + k * 0.046, 0.305, 0.012, 0.008)
            pull(g, silver, x, 4.333, 1.724, 0.11, 0.01)
            for sign in (-1, 1):
                u = x + sign * 0.11
                g.rod(steel, (u, 4.331, 1.724), (u, 4.321, 1.724), 0.016, 10, 0.014, flat_caps=True)
    for i in range(3):
        x = 4.0985 + (i - 1) * 0.95953
        for sign in (-1, 1):
            path = [(0.179, -0.074, 1.667), (0.264, -0.074, 1.703), (0.284, -0.056, 1.709)]
            path += [(u, -v, h) for u, v, h in reversed(path)]
            g.pipe(enamel, [(x + sign * u, 4.702 + v, z) for u, v, z in path], 0.018, 8)
    commons.install(g, "Tray return   /   warmers", commons.kitchen)
