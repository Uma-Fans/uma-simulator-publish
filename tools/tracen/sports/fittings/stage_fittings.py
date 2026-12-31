"""Indoor auditorium and outdoor performance equipment."""

from itertools import pairwise
from math import cos, pi, sin, tau

from craft import collection, lamp, mat
from school_clubs.music import grille
from sports.fittings.kit import (
    Unit,
    amber,
    blue,
    card,
    dark,
    ice,
    linen,
    navy,
    slate,
    woods,
)


def auditorium(k):
    a = k.a
    c = collection("02   /   Gallery and team rooms", a.court)
    looking = mat("Dressing • silver mirror", "f4faf9", 0.027, 1)
    for side in (-1, 1):
        # The stair rises along the inner edge of the first two bays, turns on
        # the high landing and returns along the glass to the long upper aisle.
        X = 107 + side * 14.96
        g = Unit()
        g.box(woods, 107 + side * 13.19, 42.31, 3.508, 0.032, 8.516, 0.189)
        g.box(a.steel, 107 + side * 13.127, 44.341, 3.426, 0.14, 4.219, 0.258)
        for j in range(4):
            x = 107 + side * 12.819
            y = 43.875 + j * 10.5
            g.box(navy, x, y, 2.675, 0.099, 1.563, 0.355)
            k.label(
                c,
                ["GALLERY", "TEAM   A", "TEAM   B", "WARM UP"][j],
                (x - side * 0.056, y, 2.672),
                0.218,
                -side * pi / 2,
            )
            for t in (-1, 1):
                g.box(a.steel, x, t * 1.966 + y, 1.5, 0.095, 0.152, 0.518)
                g.box(a.light, x - side * 0.052, t * 1.966 + y, 1.5, 0.022, 0.13, 0.417)
            if j == 0:
                continue
            lo = y - 7.875
            g.box(a.stone, X, lo + 5.25, 0.055, 3.611, 10.426, 0.012)
            for i in range(4):
                y0 = lo + 1.236 + i * 2.357
                g.box(a.lead, X, y0, 3.269, 0.343, 1.794, 0.093)
                g.box(a.light, X, y0, 3.214, 0.289, 1.676, 0.031)
                if i % 2 == 0:
                    lamp("Team rooms • ceiling light", c, (X, y0, 3.153), 91, 112, (1, 0.942, 0.864), 2.025, "AREA")
            angle = -side * pi / 2
            # Wall lockers and a shared changing bench leave an unobstructed
            # path down the centre from each opening.
            for i in range(4):
                k.place(
                    c,
                    ("locker", i),
                    "Changing • louvred steel bank",
                    (X + side * 1.398, lo + 1.075 + i * 1.233, 0.062),
                    angle,
                    lambda g, i=i: k.locker(g, 1 + 3 * i),
                )
            k.place(c, "bench", "Changing • slatted bench", (X - side * 0.615, lo + 3.214, 0.061), angle)
            k.place(c, ("bag", side > 0), "Changing • team kit", (X - side * 0.612, lo + 3.523, 0.522), angle)
            k.place(c, ("drink", side < 0), "Changing • drinks bottle", (X - side * 0.711, lo + 2.886, 0.522), angle)
            for i in range(8):
                yi = lo + 0.871 + i * 0.557
                g.box(woods, X - side * 1.728, yi, 1.73, 0.095, 0.555, 0.186)
                g.rod(a.silver, (X - side * 1.69, yi, 1.714), (X - side * 1.582, yi, 1.747), 0.016)
                if (i + side) % 3 == 0:
                    # Pleats gather over the hook. Both woven stripes follow
                    # the same folds as the fabric down to the waved hem.
                    def fold(h, u, X=X, yi=yi, side=side):
                        w = 0.137 - 0.096 * h**5
                        v = 0.017 * sin(2 * pi * u + yi) * (1 - 0.6 * h)
                        return (X - side * (1.602 + v), yi + w * u, 1.025 + 0.719 * h + 0.014 * (1 - h) * cos(5 * u))

                    levels = (0, 0.045, 0.055, 0.072, 0.11, 0.31, 0.54, 0.72, 0.88, 0.95, 1)
                    for j, (low, high) in enumerate(pairwise(levels)):
                        pts = [fold(h, i / 8) for h in (low, high) for i in range(-8, 9)]
                        g.add(
                            blue if j in (1, 3) else linen, pts, [(i, i + 1, i + 18, i + 17) for i in range(16)], True
                        )
            g.box(a.cream, X + side * 1.44, lo + 7.41, 0.434, 0.541, 3.174, 0.743)
            g.box(a.stone, X + side * 1.461, lo + 7.41, 0.796, 0.617, 3.272, 0.074)
            g.box(a.silver, X + side * 1.739, lo + 7.409, 1.721, 0.049, 3.228, 1.29)
            for i in range(4):
                yi = lo + 6.258 + 0.769 * i
                k.place(c, "tap", "Changing • basin and fittings", (X + side * 1.437, yi, 0.023), angle, k.tap)
                g.box(looking, X + side * 1.703, yi, 1.72, 0.024, 0.746, 1.183)
            k.place(c, "bench", "Changing • rest bench", (X, lo + 9.957, 0.061), 0)
        g.finish("Gallery • lobby signs, lockers and mirrors", c)
    g = Unit()
    # Two game clocks and a central LED scoreboard on the entrance wall.
    g.edge(a.lead, 107, 36.34, 6.677, 6.117, 0.256, 1.697)
    g.box(dark, 107, 36.478, 6.677, 5.945, 0.047, 1.509)
    g.box(a.steel, 107, 36.506, 6.691, 2.409, 0.011, 1.346)
    g.box(dark, 107, 36.521, 6.691, 2.325, 0.021, 1.251)
    for x, text, h, z in [(107, "08:24", 0.534, 6.753), (109.045, "22", 0.533, 6.45), (104.954, "24", 0.533, 6.45)]:
        start = len(g.v)
        g.digits(amber if x == 107 else ice, text, 0, -0.01, 0, h)
        g.pose(start, (x, 36.543, z), (0, 0, pi))
    for x, text in [(109.045, "HOME"), (104.954, "AWAY")]:
        k.label(c, text, (x, 36.526, 7.103), 0.274, pi)
    for side in (-1, 1):
        for y in (46.82, 63.63):
            x = 107 + side * 12.21
            g.box(a.lead, x, y, 4.431, 0.159, 1.052, 0.57)
            g.box(dark, x - side * 0.082, y, 4.431, 0.044, 0.951, 0.532)
            g.box(a.steel, x, y, 4.192, 0.09, 0.11, 0.359)
            k.label(c, "24", (x - side * 0.115, y, 4.424), 0.509, -side * pi / 2, amber)
            for t in (-1, 1):
                g.rod(a.silver, (x, t * 0.397 + y, 4.447), (x + side * 0.178, t * 0.397 + y, 4.028), 0.034)
    # Dimensional stage floor, folded lectern, a brass reading rail and microphone.
    g.box(a.wood, 107, 74.928, 1.009, 20.9, 3.283, 0.039)
    for i in range(20):
        g.box(a.oak, 107, 73.406 + i * 0.161, 1.032, 20.839, 0.159, 0.013)
    for x in (99.8, 103.4, 107, 110.6, 114.2):
        g.edge(a.brass, x, 73.318, 1.032, 3.598, 0.052, 0.014, 0.007)
        for y in (73.361, 73.388):
            g.box(a.lead, x, y, 1.039, 3.598, 0.013, 0.002)
    g.edge(woods, 107, 74.634, 1.092, 1.507, 0.784, 0.11)
    g.box(a.wood, 107, 74.653, 1.642, 1.195, 0.586, 1)
    g.box(woods, 107, 74.341, 1.674, 1.005, 0.051, 0.841)
    for i in range(12):
        g.box(a.wood, 106.585 + 0.075 * i, 74.298, 1.674, 0.012, 0.028, 0.806)
    g.edge(woods, 107, 74.634, 2.156, 1.462, 0.772, 0.117)
    g.edge(a.oak, 107, 74.634, 2.142, 1.471, 0.781, 0.045, 0.028)
    g.edge(a.brass, 107, 74.264, 2.241, 1.429, 0.038, 0.086)
    g.edge(woods, 107, 74.919, 2.227, 0.839, 0.046, 0.028, 0.018)
    g.rod(a.brass, (106.611, 74.927, 2.239), (107.389, 74.927, 2.239), 0.006, 8)
    g.box(navy, 107.02, 74.64, 2.229, 0.591, 0.398, 0.023)
    for i in (-1, 1):
        g.box(linen, 107.02 + i * 0.139, 74.647, 2.246, 0.266, 0.366, 0.014)
    g.turn(a.lead, 106.566, 74.428, [(2.213, 0.08), (2.241, 0.077), (2.265, 0.03)])
    g.tube(a.lead, [(106.566, 74.428, 2.259), (106.566, 74.428, 2.537), (106.709, 74.661, 2.601)], 0.012)
    g.rod(slate, (106.705, 74.65, 2.594), (106.761, 74.738, 2.629), 0.033, 12)
    g.turn(a.brass, 106.566, 74.428, [(2.256, 0.046), (2.263, 0.046), (2.275, 0.023)], 16, flat_caps=True)
    g.ell(slate, 106.764, 74.745, 2.632, 0.037, 0.04, 0.035, 12)
    grille(g, a.lead, 106.764, 74.745, 2.632, 0.037, 0.04, 0.035)
    g.rod(a.gold, (107, 74.266, 1.76), (107, 74.278, 1.76), 0.164, 32)
    g.rod(navy, (107, 74.254, 1.76), (107, 74.267, 1.76), 0.147, 32)
    k.label(c, "T", (107, 74.244, 1.749), 0.276, 0, a.gold)
    g.finish("Indoor arena • game clock, shot clocks and lectern", a.court)


def production(k):
    """Rig both stages with adjustable theatre lamps, road cases, and monitors."""
    a = k.a

    def par(g):
        g.tube(a.lead, [(-0.203, 0, 0.403), (-0.203, 0, 0.035), (0.203, 0, 0.035), (0.203, 0, 0.403)], 0.018)
        g.rod(a.lead, (-0.195, 0, 0.387), (0.196, 0, 0.387), 0.023)
        g.rod(a.silver, (0, 0, 0.382), (0, 0, 0.526), 0.027)
        for s in (-1, 1):
            g.rod(a.silver, (s * 0.128, 0, 0.072), (s * 0.218, 0, 0.072), 0.034, 8)
        g.rod(slate, (0, 0.19, 0.139), (0, -0.152, -0.031), 0.153, 14)
        g.rod(a.lead, (0, -0.152, -0.031), (0, -0.201, -0.055), 0.166, 18)
        g.rod(a.light, (0, -0.201, -0.055), (0, -0.209, -0.059), 0.119, 18)
        for side in (-1, 1):
            g.box(a.lead, side * 0.133, -0.234, -0.081, 0.019, 0.181, 0.244)

    def monitor(g):
        g.edge(a.lead, 0, 0, 0.2725, 0.483, 0.422, 0.532, 0.028)
        g.box(slate, 0, -0.211, 0.271, 0.437, 0.022, 0.473)
        for z, r in ((0.175, 0.137), (0.412, 0.064)):
            g.rod(a.lead, (0, -0.215, z), (0, -0.23, z), r, 20)
            g.rod(slate, (0, -0.229, z), (0, -0.239, z), r * 0.78, 20)
            g.rod(a.silver, (0, -0.239, z), (0, -0.24, z), r * 0.31, 16)
        for t in range(15):
            g.box(a.lead, (t - 7) * 0.027, -0.243, 0.271, 0.003, 0.005, 0.46)
        for side in (-1, 1):
            g.box(a.silver, 0.238 * side, 0, 0.293, 0.016, 0.164, 0.052)

    def flight(g):
        g.edge(slate, 0, 0, 0.332, 0.958, 0.562, 0.489)
        for x in (-0.463, 0.463):
            for y in (-0.268, 0.268):
                g.box(a.silver, x, y, 0.34, 0.035, 0.036, 0.482)
                g.rod(a.lead, (x - 0.021, y, 0.048), (x + 0.021, y, 0.048), 0.048, 10)
        for h in (0.109, 0.447, 0.561):
            g.box(a.silver, 0, 0, h, 0.969, 0.573, 0.021)
        for x in (-0.289, 0.289):
            g.box(a.silver, x, -0.293, 0.421, 0.074, 0.028, 0.098)
        g.box(card, 0, -0.283, 0.276, 0.35, 0.014, 0.131)
        g.digits(slate, "13", 0, -0.292, 0.277, 0.074)

    for c, x, y, z, rot in [(a.court, 107, 75.78, 4.282, 0), (a.theatre, 106, 119, 5.005, pi / 2)]:
        g = Unit()
        for u in (-5.727, -1.574, 1.574, 5.727):
            g.rod(a.lead, (u, 0, 0.517), (u, 0, 3.463 if c == a.court else 2.02), 0.017)
        g.rod(a.lead, (-6.37, 0, 0.519), (6.37, 0, 0.519), 0.057)
        g.finish("Production • suspended lighting truss", c, (x, y, z), rot)
        for i in (-6, -5, -4, -2, -1, 1, 2, 4, 5, 6):
            k.place(
                c,
                "par",
                "Production • yoke and projector",
                (x + i * cos(rot), y + i * sin(rot), z),
                rot + 0.14 * sin(i),
                par,
            )
    for side in (-1, 1):
        for i in range(3):
            k.place(
                a.theatre,
                "monitor",
                "Performance • speaker stack",
                (110.825, 119 + side * 9.722, 0.878 + i * 0.532),
                pi / 2 - side * 0.134,
                monitor,
            )
        for i in range(2):
            k.place(
                a.court,
                "flight",
                "Backstage • road case",
                (107 + side * 8.815, 75.606, 1.039 + i * 0.581),
                0.038,
                flight,
            )
            k.place(
                a.theatre,
                "flight",
                "Performance • road case",
                (103.314, 119 + side * (6.216 + 1.186 * i), 0.875),
                pi / 2 + 0.14,
                flight,
            )
    # Clip-on windscreen and a three-legged mic stand at stage centre.
    g = Unit()
    for i in range(3):
        t = i * tau / 3
        g.rod(slate, (106, 119, 1.064), (106 + 0.346 * cos(t), 119 + 0.346 * sin(t), 0.894), 0.016)
        x, y = 106 + 0.346 * cos(t), 119 + 0.346 * sin(t)
        g.turn(slate, x, y, [(0.875, 0.025), (0.883, 0.028), (0.897, 0.024), (0.9, 0.016)], 10, flat_caps=True)
    g.turn(slate, 106, 119, [(1.015, 0.044), (1.027, 0.059), (1.081, 0.059), (1.101, 0.034)], 16, flat_caps=True)
    g.turn(a.lead, 106, 119, [(0.952, 0.029), (1.684, 0.029), (1.684, 0.02), (2.193, 0.02)])
    g.turn(slate, 106, 119, [(1.639, 0.038), (1.692, 0.038), (1.708, 0.025)], 14, flat_caps=True)
    g.rod(slate, (106, 118.952, 2.19), (106, 119.048, 2.19), 0.046, 16, flat_caps=True)
    g.rod(a.silver, (106, 118.939, 2.19), (106, 118.953, 2.19), 0.026, 12, flat_caps=True)
    g.rod(a.silver, (106.21, 119, 2.084), (105.812, 119, 2.292), 0.017)
    g.rod(a.lead, (105.928, 119, 2.237), (105.741, 119, 2.327), 0.027, 12)
    g.rod(a.silver, (105.782, 119, 2.307), (105.769, 119, 2.314), 0.029, 16, flat_caps=True)
    g.ell(slate, 105.72, 119, 2.343, 0.044, 0.041, 0.041, 12)
    grille(g, a.silver, 105.72, 119, 2.343, 0.044, 0.041, 0.041)
    for side in (-1, 1):
        # Ten-millimetre isolation pad below the stack of three.
        g.box(slate, 110.825, 119 + side * 9.722, 0.8795, 0.396, 0.37, 0.01, pi / 2 - side * 0.134)
        for i in range(12):
            y = 119 + side * (5.84 + i * 0.467)
            g.edge(a.lead, 112.017, y, 0.864, 0.144, 0.256, 0.068, 0.019)
            g.box(a.light, 112.017, y, 0.899, 0.122, 0.225, 0.013)
    g.finish("Performance • stage edge lamps and centre microphone", a.theatre)
