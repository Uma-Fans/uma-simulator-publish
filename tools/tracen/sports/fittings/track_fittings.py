"""Equipment stores, stands, observation and track hardware."""

from math import cos, pi

from craft import collection, lamp
from joinery import arc_rect
from sports.fittings.equipment import throwing_kit
from sports.fittings.kit import (
    Unit,
    amber,
    blue,
    coral,
    dark,
    foam,
    ice,
    ivory,
    navy,
    pearl,
    tan,
    woods,
    yellow,
)


def stand(k):
    a = k.a
    c = collection("01   /   Equipment store", a.arena)
    g = Unit()
    g.box(tan, 19, 204.881, 0.049, 13.998, 8.743, 0.012)
    g.box(a.cream, 19, 209.181, 1.572, 14, 0.097, 3.052)
    # West door and four long gridded windows facing the school.
    for s in (-1, 1):
        g.box(a.cream, 19 + s * 6.95, 204.894, 1.546, 0.093, 8.749, 3.046)
    g.box(a.cream, 12.301, 200.665, 1.565, 0.602, 0.323, 3.075)
    g.box(a.cream, 13.523, 200.665, 2.773, 1.848, 0.323, 0.662)
    for x in (12.605, 14.455):
        g.box(navy, x, 200.684, 1.249, 0.087, 0.435, 2.395)
    g.box(navy, 13.537, 200.678, 2.421, 1.915, 0.433, 0.077)
    g.box(a.steel, 15.53, 200.327, 1.231, 1.94, 0.086, 2.36)
    g.box(a.lead, 15.53, 200.261, 1.219, 1.754, 0.067, 2.19)
    for i in range(12):
        g.box(foam, 14.753 + i * 0.141, 200.217, 1.211, 0.135, 0.029, 2.106)
    g.box(a.lead, 14.786, 200.167, 1.145, 0.052, 0.08, 0.341)
    g.box(a.silver, 14.613, 200.313, 2.488, 4.388, 0.215, 0.082)
    g.box(navy, 13.534, 200.457, 2.82, 2.987, 0.094, 0.338)
    k.label(c, "EQUIPMENT   STORE", (13.534, 200.401, 2.822), 0.213)
    for i in range(4):
        x = 15.896 + 2.89 * i
        for z, h in ((0.596, 1.131), (2.786, 0.638)):
            g.box(a.cream, x, 200.666, z, 2.897, 0.323, h)
        for s in (-1, 1):
            g.box(a.cream, x + s * 1.286, 200.666, 1.808, 0.329, 0.323, 1.323)
            g.box(a.steel, x + s * 1.117, 200.616, 1.813, 0.061, 0.187, 1.343)
            g.box(a.lead, x, 200.664, 1.815 + s * 0.651, 2.284, 0.45, 0.058)
        g.box(a.glass, x, 200.667, 1.813, 2.233, 0.02, 1.272)
        for j in range(-7, 8):
            g.box(a.silver, x + j * 0.138, 200.737, 1.815, 0.023, 0.024, 1.289)
        g.box(a.steel, x, 200.691, 2.146, 2.266, 0.112, 0.043)
    for x in (12.25, 15.641, 18.964, 22.158, 25.788):
        g.box(a.steel, x, 204.968, 2.966, 0.119, 8.514, 0.248)
        g.box(a.lead, x, 204.968, 2.835, 0.234, 8.514, 0.032)
    for i in range(16):
        g.box(a.steel, 19, 201.124 + 0.492 * i, 3.031, 13.865, 0.073, 0.128)
    for x in (14.998, 19.216, 23.764):
        for y in (202.462, 206.821):
            g.box(a.lead, x, y, 2.727, 2.32, 0.357, 0.093)
            for dy in (-0.093, 0.093):
                g.rod(a.light, (x - 1.09, y + dy, 2.633), (x + 1.09, y + dy, 2.633), 0.023, 10)
            for dx in (-1.052, 1.052):
                g.rod(a.silver, (x + dx, y, 2.776), (x + dx, y, 3.119), 0.011)
            for s in (-1, 1):
                g.box(a.steel, x, y + s * 0.17, 2.594, 2.313, 0.017, 0.021)
                g.box(a.steel, x + s * 1.144, y, 2.643, 0.026, 0.351, 0.105)
                for dy in (-0.093, 0.093):
                    g.rod(ivory, (x + s * 1.083, y + dy, 2.633), (x + s * 1.137, y + dy, 2.633), 0.029)
            for i in range(14):
                g.box(a.silver, x + (i - 6.5) * 0.172, y, 2.597, 0.009, 0.347, 0.013)
            lamp("Kit store • fluorescent", c, (x, y, 2.542), 58, 92, (0.878, 0.932, 1), 1.654, "AREA")
    g.finish("Under the promenade • open sliding door, barred windows and suspended lighting", c)
    throwing_kit(k, c)

    # Seat stacks are broken up into four banks and climb away from the course.
    c = a.arena
    for i in range(3):
        for bank in range(4):
            for j in range(16):
                x = -26 + (bank - 1.5) * 9.532 + (j - 7.5) * 0.532
                color = (i + bank) % 3
                k.place(
                    c,
                    ("seat", color),
                    "Grandstand • formed shell",
                    (x, 197.317 + i * 0.96, 4.56 + 0.255 * (3 - i)),
                    0,
                    lambda g, color=color: k.chair(g, [foam, navy, pearl][color]),
                )
    g = Unit()
    for b in (-1, 0, 1):
        for i in range(3):
            g.box(a.rock, -26 + b * 9.532, 197.823 + i * 0.96, 4.68 + 0.255 * (2 - i), 0.916, 0.392, 0.245)
    for x in (-43, -26, -9):
        for y in (199.843, 204.875):
            z = 8.82 + 0.142 * (y - 201.3)
            g.box(a.lead, x, y, z, 2.284, 0.428, 0.17)
            g.box(a.light, x, y, z - 0.093, 2.217, 0.361, 0.027)
            for s in (-1, 1):
                g.rod(a.silver, (x + s, y, z), (x + s, y, z + 0.309), 0.021)
    for y in (196, 198.498, 201.647, 204.784, 207.468):
        g.box(a.stone, -26, y, 4.561, 40.343, 0.017, 0.002)
    for i in range(20):
        x = -45.136 + 2.015 * i
        g.box(a.lead, x, 207.639, 4.806, 1.861, 0.029, 0.048)
        for t in (-0.788, 0.788):
            g.rod(a.silver, (x + t, 207.627, 4.806), (x + t, 207.613, 4.806), 0.012)
    # A central passage under the concrete terrace.
    for s in (-1, 1):
        for y in (199.781, 203.029, 206.724, 210.362, 213.714):
            g.box(a.steel, s * 2.767, y, 1.422, 0.14, 0.113, 2.681)
            g.box(a.lead, s * 2.699, y, 0.293, 0.043, 0.139, 0.452)
        for i in range(32):
            g.box(yellow, s * 2.318, 199.977 + 0.423 * i, 0.044, 0.074, 0.257, 0.003)
        for y in (200.56, 206.71, 212.42):
            g.box(navy, s * 2.784, y, 1.398, 0.047, 1.704, 0.536)
            k.label(c, "TRACK   01", (s * 2.752, y, 1.398), 0.242, -s * pi / 2)
    for y in (201, 206, 211):
        lamp("Walkway • soffit lamps", c, (0, y, 2.614), 69, 112, (0.922, 0.939, 1), 1.375, "AREA")
    g.finish("Grandstand • aisle landings, panel joints, tunnel graphics and suspended lamps", c)

    # Panelized fascia, air vents, drinking stations and bench pockets along the promenade.
    def panel(g):
        g.box(a.cream, 0, 0, 1.557, 4.168, 0.098, 3.013)
        g.box(a.stone, 0, -0.035, 0.286, 4.172, 0.129, 0.46)
        # A 2 mm reveal between adjacent 4.2 m panels.
        g.box(a.steel, 0, -0.043, 2.923, 4.198, 0.112, 0.235)
        g.box(a.lead, 0, -0.049, 2.26, 2.31, 0.093, 0.674)
        for j in range(9):
            g.box(a.silver, 0, -0.099, 1.98 + j * 0.071, 2.229, 0.032, 0.039)
        for s in (-1, 1):
            g.box(a.stone, s * 1.989, -0.077, 1.506, 0.174, 0.217, 2.917)
            g.rod(a.silver, (s * 1.988, -0.186, 0.366), (s * 1.988, -0.186, 2.846), 0.042)

    for s in (-1, 1):
        for x in (29, 33.2, 37.4, 41.6, 45.8, 57.6, 61.8, 66):
            y = 195 if s < 0 and x < 48 else 200.5
            k.place(c, "fascia", "Grandstand • intake louvres", (x * s, y, 0.04), 0, panel)
            if x in (33.2, 41.6, 61.8):
                k.place(c, "bench", "Concourse • bench", (x * s, y - 0.52, 0.042), 0, k.bench)

    # Judges' lookout worktops. Each cabin is reached through the roofed ladder opening.
    def cabin(g):
        g.edge(woods, 0, 1.064, 19.619, 2.885, 0.579, 0.072)
        g.box(a.lead, 0, 0.954, 19.898, 0.12, 0.104, 0.523)
        g.edge(a.lead, 0, 0.864, 20.13, 0.633, 0.093, 0.392)
        g.box(dark, 0, 0.814, 20.13, 0.577, 0.014, 0.323)
        g.digits(ice, "01:02", 0, 0.805, 20.13, 0.092)
        g.box(a.lead, -0.863, 0.851, 19.714, 0.224, 0.192, 0.147)
        for s in (-1, 1):
            g.box(a.steel, s * 1.177, 1.14, 19.232, 0.059, 0.069, 0.793)
            g.box(a.silver, s * 1.631, 0, 20.51, 0.073, 0.074, 1.14)
        g.edge(navy, -0.404, 0.243, 19.32, 0.461, 0.47, 0.077)
        g.turn(a.steel, -0.404, 0.243, [(18.846, 0.236), (18.877, 0.236), (18.89, 0.043), (19.29, 0.043)], 12)

    for x, y in [(-149, 394), (149, 394), (-32, 398), (32, 398), (-149, 219), (149, 219)]:
        k.place(a.towers, "cabin", "Observers • timing console", (x, y, 0), pi if y > 300 else 0, cabin)


def starting_blocks(g, a, x):
    """One portable sprint rail stowed vertically on a timing gantry foot."""
    first = len(g.v)
    g.edge(a.silver, 0, 0.418, 0.016, 0.078, 0.836, 0.032)
    for y in (0.069, 0.772):
        g.edge(a.lead, 0, y, -0.017, 0.364, 0.073, 0.041)
        g.box(a.steel, 0, y, -0.053, 0.096, 0.054, 0.041)
    for j in range(13):
        g.box(dark, 0, 0.106 + j * 0.051, 0.033, 0.043, 0.012, 0.003)
    for side in (-1, 1):
        y = 0.354 + side * 0.117
        g.rod(a.steel, (0.027 * side, y, 0.025), (0.225 * side, y, 0.025), 0.021, 8, flat_caps=True)
        g.rod(a.silver, (0.223 * side, y, 0.025), (0.238 * side, y, 0.025), 0.026, 6, flat_caps=True)
        pedal = len(g.v)
        g.edge(a.lead, 0, 0.088, 0, 0.151, 0.214, 0.036)
        g.edge(navy, 0, 0.09, 0.019, 0.134, 0.193, 0.016)
        for j in range(6):
            g.box(blue, 0, 0.022 + j * 0.028, 0.028, 0.118, 0.008, 0.006)
        g.pose(pedal, (side * 0.135, y, 0.025), (0.95 + side * 0.103, 0, 0))
    g.pose(first, (x, -0.209, 0.879), (pi / 2, 0, 0))


def field(k):
    a = k.a
    c = a.race

    # Ground sockets and through-bolted rail clamps are shared along both straights.
    def clamp(g):
        g.turn(a.steel, 0, 0, [(0.051, 0.093), (0.063, 0.091), (0.075, 0.067), (0.154, 0.06)], 10, flat_caps=True)
        g.box(a.steel, 0, 0, 1.058, 0.189, 0.152, 0.054)
        g.box(a.rail, 0, 0, 1.151, 0.088, 0.126, 0.172)
        for s in (-1, 1):
            g.rod(a.silver, (0, s * 0.06, 1.159), (0, s * 0.069, 1.159), 0.016, 6, flat_caps=True)

    for s in (-1, 1):
        for rad in (84, 74, 70, 55, 51, 41, 38):
            for lo, hi in [(-124, -80), (-76, 76), (80, 124)] if s < 0 else [(-124, 124)]:
                n = round((hi - lo) / 3.4)
                for i in range(n + 1):
                    x = lo + (hi - lo) * i / n
                    k.place(c, "clamp", "Track • socket and top rail fitting", (x, a.CY + rad * s, 0), 0, clamp)

    # Portable timing gantry overlooking the finish, away from circulation routes.
    def timing(g):
        for s in (-1, 1):
            x = s * 2.97
            g.box(a.stone, x, 0, 0.441, 0.774, 0.794, 0.876)
            g.box(a.lead, x, 0, 2.301, 0.226, 0.28, 4.008)
            g.box(a.silver, x, -0.133, 2.489, 0.053, 0.028, 3.798)
            starting_blocks(g, a, x)
            g.rod(a.steel, (x, 0, 2.09), (x + s * 1.56, 0.013, 3.29), 0.076)
        g.edge(a.lead, 0, 0, 4.168, 9.83, 0.492, 2.437, 0.146)
        g.box(dark, 0, -0.249, 4.163, 9.634, 0.023, 2.206)
        g.digits(amber, "01:12.48", 0.861, -0.272, 4.299, 0.962)
        for i in range(14):
            g.box(a.silver, 0, 0.249, 3.304 + i * 0.134, 9.517, 0.027, 0.06)
        for x in (-4.71, -2.107, 4.71):
            g.box(a.steel, x, -0.273, 4.166, 0.033, 0.034, 2.137)
        g.digits(ice, "03", -3.318, -0.296, 4.229, 0.62)

    for x, y, angle in ((31.65, 220.645, pi), (-23, 393.896, 0)):
        k.place(c, "timer", "Course • timing display", (x, y, 0), angle, timing)
        k.label(c, "L A P", (x - 3.31 * cos(angle), y - 0.317 * cos(angle), 3.521), 0.286, angle)
        k.label(
            c,
            "T R A C E N    /    S P L I T    T I M E",
            (x + 0.872 * cos(angle), y - 0.317 * cos(angle), 3.48),
            0.236,
            angle,
        )
        g = Unit()
        for z in (1.01, 1.516):
            g.rod(a.rail, (x + 7.214, y, z), (x + 7.408, y, z), 0.126, 16)
            g.rod(a.lead, (x + 7.405, y, z), (x + 7.453, y, z), 0.087, 14)
        g.turn(a.lead, x + 7.312, y, [(0.02, 0.288), (0.113, 0.285), (0.189, 0.094), (1.604, 0.077)], 16)
        g.finish("Timing • paired photo cells", c)

    # Two compact shelters on the far straight, facing the inner lawn.
    def shelter(g):
        g.box(a.rock, 0, 0, 0.083, 23.61, 4.328, 0.166)
        for i in range(3):
            g.box(a.stone, 0, 0.919 * (i - 1), 0.29 + 0.128 * i, 23.08, 0.92, 0.254 + 0.256 * i)
        for i in range(7):
            x = (i - 3) * 3.8
            g.box(a.steel, x, 1.695, 2.201, 0.17, 0.229, 4.092)
            g.box(a.lead, x, -0.033, 4.27, 0.132, 4.483, 0.156)
            g.rod(a.lead, (x, 1.691, 3.272), (x, -0.361, 4.291), 0.069)
            if i < 6:
                g.box(a.glass, x + 1.9, 1.647, 2.211, 3.772, 0.034, 3.805)
                for dx in (0.95, 1.9, 2.85):
                    g.box(a.steel, x + dx, 1.658, 2.19, 0.06, 0.091, 3.976)
        g.box(a.roof, 0, -0.078, 4.443, 23.698, 4.622, 0.194)
        for i in range(39):
            g.box(a.steel, (i - 19) * 0.611, -0.079, 4.55, 0.036, 4.562, 0.049)
        g.box(ivory, 0, -2.391, 4.392, 23.817, 0.18, 0.383)
        for side in (-1, 1):
            g.box(a.glass, side * 11.476, 0.139, 2.177, 0.043, 3.206, 3.976)
            g.box(a.steel, side * 11.476, -1.456, 2.183, 0.171, 0.16, 4.047)

    for s in (-1, 1):
        x = s * 86.42
        k.place(a.arena, "shelter", "Far straight • team stand", (x, 396.636, 0), 0, shelter)
        for i in range(3):
            for j in range(36):
                color = (i + j // 12) % 3
                k.place(
                    a.arena,
                    ("seat", color),
                    "Team stand • formed shell",
                    (x + (j - 17.5) * 0.551 + (j // 12 - 1) * 0.828, 396.636 + 0.919 * (i - 1), 0.417 + 0.256 * i),
                    pi,
                )

    def hurdle(g):
        for side in (-1, 1):
            x = 0.55 * side
            section = arc_rect(0.058, 0.064, 0.003, 1)
            g.polygon(a.silver, [(x + u, 0.042 + v) for u, v in section], 0.168, 0.716)
            for y in (-0.15, 0.48):
                g.box(navy, x, y, 0.005, 0.061, 0.072, 0.010)
            g.box(a.steel, x, 0, 0.429, 0.058, 0.056, 0.796)
            g.box(a.rail, x, 0, 0.801, 0.039, 0.041, 0.292)
            g.box(navy, x, 0, 0.726, 0.07, 0.063, 0.043)
        section = arc_rect(0.081, 0.077, 0.003, 1)
        g.loft(ivory, [[(x, y, 0.948 + z) for y, z in section] for x in (-0.581, 0.581)])
        for x in (-0.419, -0.134, 0.134, 0.419):
            g.box(navy, x, 0, 0.948, 0.142, 0.083, 0.079)

    for x0, y0, count in ((-65, 293.5, 6), (84, 321.5, 5)):
        for j in range(3):
            y = y0 + (j - 1) * 2.66
            for i in range(count):
                k.place(
                    c,
                    "hurdle",
                    "Infield • adjustable hurdle",
                    (x0 + (i - (count - 1) * 0.5) * 8.5, y, 0.052),
                    pi / 2,
                    hurdle,
                )
            for i in range(7):
                p = (x0 + (i - 3) * 8.5, y + 1.32, 0.052)
                k.place(c, ("cone", j), "Infield • course markers", p, 0)

    def canopy(g):
        for s in (-1, 1):
            for t in (-1, 1):
                x, y = s * 3.32, t * 2.064
                g.turn(a.steel, x, y, [(0, 0.158), (0.071, 0.158), (0.113, 0.044), (2.564, 0.04)])
                g.rod(a.silver, (x, y, 2.559), (0, 0, 3.486), 0.033)
            g.box(blue, 0, s * 2.116, 2.45, 6.947, 0.041, 0.253)
            g.box(navy, s * 3.449, 0, 2.45, 0.041, 4.237, 0.253)
        g.frustum(blue, 0, 0, 2.554, 3.594, 6.935, 4.277, 2.149, 0.066)
        for i in range(5):
            g.frustum(ivory, (i - 2) * 0.856, 0, 2.557, 3.596, 0.338, 4.292, 0.103, 0.07)

    for x in (-46, 37):
        k.place(c, "marquee", "Infield • recovery canopy", (x, 307.47, 0.052), 0, canopy)
        for dx in (-1.339, 1.339):
            k.place(c, "bench", "Infield • team bench", (x + dx, 308.717, 0.052), 0)
            k.place(
                c,
                ("bag", dx > 0),
                "Recovery • kit bag",
                (x + dx, 308.73, 0.513),
                -0.12,
                lambda g, dx=dx: k.bag(g, coral if dx > 0 else navy),
            )
            k.place(
                c,
                ("drink", dx > 0),
                "Recovery • flask",
                (x + dx + 0.452, 308.71, 0.513),
                0,
                lambda g, dx=dx: k.bottle(g, blue if dx > 0 else yellow),
            )
        k.label(c, "T R A C E N    /    T R A I N I N G", (x, 305.321, 2.453), 0.218)
