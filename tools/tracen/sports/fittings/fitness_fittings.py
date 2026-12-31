"""Conditioning equipment, tennis and weight room details."""

from math import cos, pi, sin, tau

from sports.fittings.kit import (
    Unit,
    amber,
    blue,
    coral,
    dark,
    foam,
    green,
    ice,
    ivory,
    linen,
    navy,
    pine,
    slate,
    tan,
    woods,
    yellow,
)


def conditioning(k):
    a = k.a
    c = a.fitness

    def bike(g):
        for y in (-0.53, 0.52):
            g.rod(a.lead, (-0.291, y, 0.062), (0.291, y, 0.062), 0.046)
            for x in (-0.26, 0.26):
                g.rod(slate, (x - 0.04, y, 0.058), (x + 0.04, y, 0.058), 0.055)
        g.box(blue, 0, 0, 0.115, 0.116, 1.153, 0.095)
        g.tube(a.lead, [(0, -0.49, 0.113), (0, -0.08, 0.412), (0, 0.526, 0.922), (0, 0.434, 0.114)], 0.064)
        g.rod(blue, (0, -0.11, 0.298), (0, -0.293, 0.864), 0.069, 12)
        g.rod(a.silver, (0, -0.293, 0.841), (0, -0.346, 1), 0.034, 12)
        g.rod(a.silver, (0, 0.519, 0.807), (0, 0.566, 1.252), 0.035, 12)
        g.edge(slate, 0, -0.316, 1.012, 0.259, 0.286, 0.084, 0.091)
        g.edge(slate, 0, -0.189, 1.021, 0.132, 0.223, 0.065, 0.06)
        g.rod(a.lead, (-0.056, 0.456, 0.404), (0.056, 0.456, 0.404), 0.236, 28)
        g.rod(blue, (-0.064, 0.456, 0.404), (0.064, 0.456, 0.404), 0.201, 28)
        g.rod(a.silver, (-0.071, 0.456, 0.404), (0.071, 0.456, 0.404), 0.169, 28)
        g.rod(a.lead, (-0.101, 0.456, 0.404), (0.101, 0.456, 0.404), 0.062, 16)
        for side in (-1, 1):
            x = side * 0.097
            g.rod(a.silver, (x, -0.058, 0.331), (x, -0.171, 0.331 + 0.134 * side), 0.017)
            g.edge(a.lead, x + side * 0.043, -0.171, 0.331 + side * 0.134, 0.119, 0.084, 0.031)
            g.rod(slate, (x, -0.171, 0.331 + side * 0.134), (x + side * 0.073, -0.171, 0.331 + side * 0.134), 0.013)
            g.rod(slate, (0, 0.576, 1.192), (side * 0.276, 0.448, 1.178), 0.024)
            g.tube(
                slate,
                [(side * 0.276, 0.448, 1.178), (side * 0.276, 0.179, 1.173), (side * 0.204, 0.093, 1.281)],
                0.024,
            )
            g.rod(a.silver, (side * 0.27, 0.347, 1.177), (side * 0.27, 0.24, 1.175), 0.028)
        g.edge(a.lead, 0, 0.487, 1.31, 0.271, 0.218, 0.084)
        g.edge(dark, 0, 0.482, 1.355, 0.219, 0.169, 0.008)
        g.rod(slate, (-0.102, -0.058, 0.331), (0.102, -0.058, 0.331), 0.115, 18)

    for j in range(5):
        k.place(c, "bike", "Cardio • belt-drive cycle", (162.423, 53.486 + 1.412 * j, 0.053), pi / 2, bike)

    def tower(g):
        for side in (-1, 1):
            x = side * 0.81
            g.box(a.lead, x, 0, 0.068, 0.145, 1.426, 0.106)
            for y in (-0.602, 0.62):
                g.box(slate, x, y, 0.031, 0.227, 0.239, 0.061)
                g.box(a.steel, x, y, 1.184, 0.115, 0.117, 2.207)
                g.box(a.lead, x, y, 2.306, 0.146, 0.139, 0.121)
                for i in range(17):
                    g.rod(slate, (x - 0.071, y, 0.511 + i * 0.081), (x + 0.071, y, 0.511 + i * 0.081), 0.009)
            g.box(a.lead, x, 0, 2.347, 0.159, 1.452, 0.113)
            for z in (0.186, 1.899):
                g.box(a.lead, x, 0.324, z, 0.37, 0.492, 0.128)
            for y in (0.183, 0.433):
                g.rod(a.silver, (x, y, 0.233), (x, y, 1.89), 0.018)
            for i in range(15):
                g.edge(slate, x, 0.321, 0.285 + i * 0.059, 0.31, 0.373, 0.052)
                g.box(yellow, x - 0.08, 0.128, 0.285 + i * 0.059, 0.071, 0.021, 0.021)
            g.rod(a.silver, (x, 0.303, 1.137), (x, 0.303, 2.34), 0.011)
            g.tube(slate, [(x, 0.311, 2.347), (x, -0.605, 2.37), (x, -0.739, 2.26), (x, -0.739, 1.389)], 0.009)
            g.rod(blue, (x - 0.083, -0.618, 2.271), (x + 0.083, -0.618, 2.271), 0.095, 18)
            g.rod(a.silver, (x - 0.092, -0.618, 2.271), (x + 0.092, -0.618, 2.271), 0.031, 12)
            g.tube(a.silver, [(x - 0.112, -0.739, 1.236), (x, -0.739, 1.39), (x + 0.112, -0.739, 1.236)], 0.013)
            g.rod(slate, (x - 0.114, -0.739, 1.236), (x + 0.114, -0.739, 1.236), 0.024)
        g.box(a.lead, 0, 0.617, 0.083, 1.652, 0.116, 0.107)
        g.box(blue, 0, 0.617, 2.232, 1.737, 0.131, 0.171)
        g.rod(slate, (-0.796, -0.611, 2.312), (0.796, -0.611, 2.312), 0.038)
        g.box(slate, 0, 0.611, 1.078, 0.832, 0.184, 1.897)
        g.edge(navy, 0, 0.485, 1.249, 0.642, 0.169, 1.241)
        g.edge(slate, 0, 0.036, 0.54, 0.487, 0.615, 0.124)
        g.box(a.silver, 0, 0.078, 0.299, 0.108, 0.122, 0.411)
        g.box(a.lead, 0, 0.262, 0.081, 0.174, 0.736, 0.071)

    for x in (165.801, 169.19):
        for i, y in enumerate((49.132, 52.856)):
            k.place(c, "tower", "Strength • dual pulley trainer", (x, y, 0.053), pi * i, tower)

    def console(g):
        for side in (-1, 1):
            for y in (-0.773, 0.669):
                g.box(slate, side * 0.31, y, 0.067, 0.089, 0.115, 0.031)
            g.box(a.lead, side * 0.373, 0.02, 0.309, 0.082, 1.816, 0.014)
            for i in range(21):
                g.box(a.steel, side * 0.373, -0.819 + i * 0.081, 0.318, 0.081, 0.002, 0.002)
        for i in range(26):
            g.box(slate, 0, -0.878 + 0.057 * i, 0.295, 0.545, 0.003, 0.001)
        origin = (0, 0.641, 1.461)
        start = len(g.v)
        g.edge(dark, 0, 0, 0.097, 0.41, 0.196, 0.018, 0.013)
        for i in range(15):
            h = 0.024 + 0.025 * (1 + sin(i * 0.79))
            g.box(ice, -0.172 + i * 0.012, 0.024 + h * 0.48, 0.109, 0.008, h, 0.002)
        for i in range(8):
            g.box(amber, 0.047 + i * 0.019, 0.045, 0.109, 0.014, 0.035, 0.003)
        for i in range(9):
            g.box(blue, -0.171 + 0.042 * i, -0.031, 0.109, 0.03, 0.017, 0.003)
        for t in (-1, 1):
            g.turn(yellow, t * 0.231, -0.064, [(0.081, 0.024), (0.092, 0.022)], 10)
            g.turn(slate, t * 0.317, 0.031, [(0.081, 0.061), (0.092, 0.058)], 14)
        g.pose(start, origin, (0.443, 0, 0))
        g.tube(coral, [(0, 0.49, 1.436), (-0.029, 0.394, 1.332), (0.089, 0.374, 1.172), (0.119, 0.402, 1.216)], 0.006)

    for i in range(15):
        k.place(c, "console", "Cardio • tread rails and display", (162.13, 32 + 1.44 * i, 0), pi / 2, console)

    def bar(g):
        for s in (-1, 1):
            for x, r in ((0.747, 0.191), (0.807, 0.155), (0.866, 0.134)):
                g.rod(a.lead, (x * s, 0.269, 1.288), ((x + 0.009) * s, 0.269, 1.288), r, 24)
            g.rod(blue, (0.843 * s, 0.269, 1.288), (0.879 * s, 0.269, 1.288), 0.094, 20)
            g.rod(a.silver, (0.929 * s, 0.269, 1.288), (0.987 * s, 0.269, 1.288), 0.043, 16)
            g.rod(a.lead, (0.941 * s, 0.269, 1.299), (0.943 * s, 0.273, 1.372), 0.011)
            for i in range(12):
                x = (0.236 + i * 0.018) * s
                g.rod(a.lead, (x, 0.269, 1.288), (x + 0.003, 0.269, 1.288), 0.024, 10)
            for y in (-0.178, 0.798):
                g.box(slate, 0.581 * s, y, 0.066, 0.173, 0.202, 0.037)
            g.box(a.lead, s * 0.581, 0.385, 1.581, 0.094, 0.094, 0.026)
            g.box(a.lead, s * 0.581, 0.249, 1.268, 0.092, 0.028, 0.068)
            g.box(a.steel, s * 0.581, 0.338, 1.122, 0.132, 0.036, 0.083)
            for y in (-0.859, 0.511):
                g.rod(a.silver, (s * 0.168, y, 0.454), (s * 0.172, y, 0.454), 0.011, 8)
        g.edge(slate, 0, -0.239, 0.533, 0.334, 1.293, 0.037, 0.033)
        g.edge(slate, 0, 0.511, 0.537, 0.335, 0.185, 0.051, 0.029)

    for x in (165.785, 169.18):
        for y in (35, 38.51, 41.9, 45.52):
            k.place(c, "bar", "Strength • collar, press hooks and pads", (x, y, 0), 0, bar)
    g = Unit()
    for i in range(11):
        for j in range(3):
            x = 162.6 + 1.054 * i + (j - 1) * 0.331
            g.box(ivory, x, 63.054, 1.461, 0.129, 0.023, 0.068)
            g.digits(navy, f"{3 * i + j + 1:02}", x, 63.042, 1.459, 0.039)
            g.rod(a.lead, (x - 0.067, 63.069, 1.089), (x - 0.067, 63.03, 1.089), 0.031, 16)
            g.rod(a.silver, (x - 0.067, 63.029, 1.089), (x - 0.067, 63.026, 1.089), 0.014, 10)
    for i in range(3):
        x = 165.3 + 2.92 * i
        for j in range(8):
            g.edge(woods, x + (j - 3.5) * 0.106, 59.08, 0.534, 0.097, 3.145, 0.019, 0.006)
        for y in (57.794, 60.337):
            for side in (-1, 1):
                g.box(a.lead, x + side * 0.216, y, 0.301, 0.296, 0.108, 0.322)
                g.rod(a.silver, (x + side * 0.339, y, 0.316), (x + side * 0.37, y, 0.316), 0.024, 6)

        k.place(c, ("bag", i % 2 == 0), "Changing • kit bags", (x, 58.432, 0.544), 0.08)
        k.place(c, ("drink", i % 2 > 0), "Changing • water", (x - 0.17, 59.311, 0.544), 0.26)
        for j in range(3):
            g.edge(linen if j != 1 else blue, x, 60.21, 0.575 + j * 0.059, 0.326, 0.484, 0.061, 0.037)
    for j in range(4):
        x = 172.14
        y = 31 + j * 6.699
        g.box(a.lead, x, y, 3.825, 1.336, 1.296, 0.131)
        g.box(a.rail, x, y, 3.749, 1.241, 1.19, 0.051)
        for i in range(17):
            g.box(a.steel, x - 0.501 + 0.063 * i, y, 3.711, 0.025, 0.881, 0.049)
    # Wood and frosted-glass changing screen with open connections at the ends.
    for i in range(4):
        x = 164.247 + i * 2.19
        g.box(woods, x, 55.991, 0.532, 2.161, 0.113, 0.968)
        g.box(foam, x, 55.991, 1.668, 2.161, 0.043, 1.354)
        for j in range(8):
            g.box(a.steel, x + (j - 3.5) * 0.269, 55.991, 1.156, 0.03, 0.121, 2.19)
        g.box(a.lead, x, 55.991, 2.353, 2.19, 0.146, 0.084)
        g.box(a.lead, x - 1.079, 55.991, 1.18, 0.064, 0.139, 2.266)
    g.box(a.lead, 171.922, 55.991, 1.18, 0.065, 0.139, 2.266)
    for s in (-1, 1):
        g.box(a.glass, 167.5 + s * 1.097, 29.603, 1.253, 0.032, 1.172, 2.338)
        g.box(a.lead, 167.5 + s * 1.097, 30.161, 1.249, 0.091, 0.072, 2.34)
        for h in (0.144, 1.278, 2.402):
            g.box(a.lead, 167.5 + s * 1.097, 29.612, h, 0.086, 1.18, 0.078)
        for h in (0.957, 1.308):
            g.rod(a.silver, (167.5 + s * 1.033, 29.995, h), (167.5 + s * 1.097, 29.995, h), 0.015)
            g.rod(a.silver, (167.5 + s * 1.072, 29.995, h), (167.5 + s * 1.119, 29.995, h), 0.035)
        g.box(a.silver, 167.5 + s * 1.033, 29.995, 1.133, 0.074, 0.048, 0.432)
    g.box(navy, 167.5, 28.111, 2.896, 5.644, 0.103, 0.362)
    k.label(c, "S T R E N G T H    /    C A R D I O", (167.5, 28.051, 2.901), 0.233)
    g.finish("Fitness • louvred screens, changing area, entrance and ventilation", c)


def racquets(k):
    a = k.a
    c = a.tennis

    def racquet(g):
        g.rod(slate, (0, -0.353, 0.023), (0, -0.132, 0.023), 0.019, 12)
        g.rod(ivory, (0, -0.355, 0.023), (0, -0.341, 0.023), 0.022, 10)
        g.tube(
            navy,
            [(0.019 * cos(i * pi / 6), -0.337 + i * 0.014 / 12, 0.023 + 0.019 * sin(i * pi / 6)) for i in range(157)],
            0.0013,
            4,
        )
        for s in (-1, 1):
            g.rod(blue, (0, -0.13, 0.023), (s * 0.082, 0.036, 0.023), 0.009, 10)
        g.tube(blue, [(0.134 * cos(i * tau / 36), 0.17 + 0.177 * sin(i * tau / 36), 0.023) for i in range(37)], 0.012)
        for i in range(-8, 9):
            d = 0.177 * (1 - (i / 9) ** 2) ** 0.5
            x = i * 0.134 / 9
            g.rod(ivory, (x, 0.17 - d, 0.023), (x, 0.17 + d, 0.023), 0.0009, 5)
        for i in range(-10, 11):
            d = 0.134 * (1 - (i / 11) ** 2) ** 0.5
            y = 0.17 + 0.177 * i / 11
            g.rod(ivory, (-d, y, 0.023), (d, y, 0.023), 0.0009, 5)

    for i, x in enumerate((102.4, 137.22)):
        g = Unit()
        for j, (dx, y) in enumerate(((-10.4, -4.6), (1.3, 1.7), (4.23, 5.8), (-1.279, 7.947), (-1.205, 7.834))):
            k.place(
                c,
                ("ball", 2),
                "Tennis • hand-stitched felt",
                (x + dx, 16.6 + y, 0.05),
                j * 0.439,
                lambda g: k.ball(g, 2),
            )
        for t in (-1, 1):
            k.place(
                c, "racquet", "Tennis • strung racquet", (x + t * 2.638, 24.418, 0.521), pi / 2 + 0.21 * t, racquet
            )
            k.place(c, ("drink", t > 0), "Tennis • bottle", (x + t * 2.129, 24.447, 0.522), 0)
            k.place(c, ("bag", t > 0), "Tennis • carry bag", (x + t * 4.19, 24.432, 0.522), 0)
            for l in (3.236, 3.352):
                k.place(c, ("ball", 2), "Tennis • spare balls", (x + t * l, 24.423, 0.52), l * 3)
            # Pair of flip scoreboards on the court side of the umpire's chair,
            # linked to the two forward uprights below the seat.
            g.box(navy, t * 0.466, 6.909, 1.558, 0.744, 0.062, 0.494)
            g.digits(ivory, str([15, 30][(i + (t > 0)) % 2]), t * 0.466, 6.875, 1.562, 0.314)
            g.box(a.lead, t * 0.466, 6.949, 1.758, 0.742, 0.029, 0.042)
            g.rod(a.steel, (t * 0.102, 6.915, 1.827), (t * 0.83, 6.915, 1.827), 0.014)
            for u in (-0.209, 0.209):
                xx = t * 0.466 + u
                g.rod(a.silver, (xx, 6.915, 1.784), (xx, 6.915, 1.835), 0.013)
                g.rod(a.brass, (xx, 6.873, 1.773), (xx, 6.954, 1.773), 0.014)
            g.rod(a.steel, (t * 0.371, 6.939, 1.756), (t * 0.371, 7.011, 1.756), 0.022)
            # One crank per post. Route the head cable down the outside
            # to the drum between the two cheeks, clear of the playing area.
            y = 6.395 * t
            g.turn(
                a.lead, 0, y, [(0.823, 0.059), (0.837, 0.065), (0.946, 0.065), (0.961, 0.059)], 12, flat_caps=True
            )
            g.rod(a.silver, (-0.041, y, 0.89), (-0.17, y, 0.89), 0.034, 12, flat_caps=True)
            for end in (-0.074, -0.144):
                g.rod(a.brass, (end, y, 0.89), (end - 0.011, y, 0.89), 0.061, 14, flat_caps=True)
            for j in range(5):
                xx = -0.09 - 0.012 * j
                g.rod(a.lead, (xx, y, 0.89), (xx - 0.008, y, 0.89), 0.042, 12, flat_caps=True)
            g.tube(a.lead, [(-0.118, y + t * 0.039, 0.892), (-0.087, y, 1.094), (-0.037, y, 1.111)], 0.006)
            g.rod(a.brass, (-0.171, y, 0.89), (-0.171, y + t * 0.094, 0.792), 0.015)
            g.rod(
                a.lead,
                (-0.164, y + t * 0.094, 0.792),
                (-0.254, y + t * 0.094, 0.792),
                0.018,
                10,
                0.023,
                flat_caps=True,
            )
        g.finish("Tennis • net tensioners and manual score cards", c, (x, 16.6, 0))


def fitness_details(k):
    a = k.a
    c = a.fitness

    def poster(g):
        # Graphic of a runner on a colour-block event poster.
        g.box(a.silver, 0, 0, 1.696, 0.403, 0.031, 0.637)
        g.box(navy, 0, -0.021, 1.696, 0.377, 0.014, 0.607)
        for i in range(9):
            g.box(blue, 0, -0.031, 1.449 + 0.052 * i, 0.357, 0.004, 0.019)
        g.rod(yellow, (0.082, -0.047, 1.886), (0.082, -0.032, 1.886), 0.042, 16)
        g.tube(
            ivory,
            [(0.052, -0.043, 1.836), (-0.026, -0.043, 1.707), (-0.079, -0.043, 1.589), (-0.159, -0.043, 1.607)],
            0.017,
        )
        g.tube(ivory, [(-0.034, -0.043, 1.71), (0.096, -0.043, 1.673), (0.087, -0.043, 1.559)], 0.017)
        g.tube(
            yellow,
            [
                (-0.126, -0.043, 1.787),
                (-0.041, -0.043, 1.837),
                (0.037, -0.043, 1.806),
                (0.076, -0.043, 1.76),
                (0.13, -0.043, 1.824),
            ],
            0.011,
        )
        g.digits(ivory, "06-18", 0, -0.047, 1.474, 0.064)

    def pot(g):
        g.turn(tan, 0, 0, [(0, 0.157), (0.023, 0.181), (0.341, 0.224), (0.377, 0.237), (0.39, 0.225)], 20)
        g.turn(slate, 0, 0, [(0.387, 0.21), (0.394, 0.216)], 20)
        for i in range(16):
            t = i * 2.4
            r = 0.184 + 0.176 * (0.5 + 0.5 * cos(i))
            h = 1.43 - 0.037 * i
            start = len(g.v)
            g.rod(pine, (0, 0, 0.391), (r * 0.836, 0, h * 0.821), 0.006)
            g.add(
                green,
                [
                    (r * 0.712, 0, h * 0.763),
                    (r * 0.823, -0.104, h * 0.923),
                    (r + 0.079, 0, h),
                    (r * 0.823, 0.103, h * 0.923),
                    (r * 0.902, 0, h * 0.854),
                ],
                [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)],
                True,
            )
            g.pose(start, (0, 0, 0), (0, 0, t))

    for y in (36, 43, 50):
        for x in (163.74, 171.26):
            k.place(c, "poster", "Fitness • training poster", (x, y - 0.241, 0), 0, poster)
    for x, y in [(161.769, 29.93), (173.35, 30.119), (161.266, 62.75), (172.966, 57.016)]:
        k.place(c, "pot", "Training • potted ficus", (x, y, 0.052), 0, pot)
