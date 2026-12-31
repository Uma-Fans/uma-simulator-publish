"""Poolside fittings and lane equipment."""

from math import cos, pi, sin

from sports.fittings.kit import Unit, blue, coral, ivory, linen, navy, slate, yellow


def natatorium(k):
    a = k.a
    c = a.aquatic
    g = Unit()
    # Depth signs describe the modeled water column. The reference's high boards
    # are set dressing. They are not a dimensioned aquatic-facility specification.
    for side in (-1, 1):
        for i in range(7):
            y = 45.092 + 3.941 * i
            x = 144 + side * 8.078
            g.box(a.steel, x, y, 1.673, 0.194, 3.917, 0.024)
            for j in range(54):
                g.box(a.lead, x, y + (j - 26.5) * 0.072, 1.687, 0.138, 0.022, 0.004)
        for y in (45.84, 68.16):
            for t in (-1, 1):
                g.turn(
                    a.silver, 144 + side * 7.85, y + 0.343 * t, [(1.728, 0.089), (1.749, 0.087), (1.776, 0.047)], 16
                )
        for x in (136.483, 141.509, 146.532, 151.558):
            g.box(a.lead, x, 57 + side * 13.184, 1.675, 1.266, 0.174, 0.021)
            for j in range(31):
                g.box(a.steel, x + (j - 15) * 0.038, 57 + side * 13.184, 1.689, 0.017, 0.144, 0.018)
    for i in range(6):
        x = 137.75 + i * 2.5
        g.box(ivory, x, 43.999, 1.954, 0.326, 0.042, 0.261)
        for t in (-1, 1):
            g.rod(a.silver, (x + t * 0.225, 44.051, 1.75), (x + t * 0.225, 44.051, 2.139), 0.016)
            g.rod(a.silver, (x + t * 0.191, 44.576, 1.96), (x + t * 0.227, 44.518, 2.104), 0.018)
            g.rod(a.silver, (x + t * 0.191, 44.576, 1.771), (x + t * 0.191, 44.576, 1.96), 0.017)
        g.rod(a.silver, (x - 0.19, 44.576, 1.811), (x + 0.19, 44.576, 1.811), 0.022)
        for j in range(7):
            g.box(ivory, x, 44.113 + 0.031 * j, 2.275 - 0.004 * j, 0.484, 0.009, 0.008)
        k.label(c, str(6 - i), (x, 43.975, 1.947), 0.219, 0, navy)
    for s in (-1, 1):
        g.box(a.glass, 144 + s * 1.759, 36.906, 2.952, 0.039, 1.798, 2.519)
        for h in (1.778, 2.761, 4.156):
            g.box(a.lead, 144 + s * 1.759, 36.906, h, 0.083, 1.803, 0.128)
        g.box(a.lead, 144 + s * 1.759, 37.757, 2.95, 0.087, 0.099, 2.52)
        g.box(a.silver, 144 + s * 1.686, 37.412, 2.841, 0.082, 0.104, 0.571)
    g.box(a.lead, 144, 34.367, 4.72, 6.668, 0.062, 0.413)
    k.label(c, "T R A C E N     /     A Q U A T I C S", (144, 34.323, 4.727), 0.282)
    # Backstroke flags and height-adjustable net anchors.
    for y in (49.5, 64.5):
        for side in (-1, 1):
            x = 144 + side * 7.78
            g.turn(a.silver, x, y, [(1.731, 0.084), (1.748, 0.081), (1.831, 0.028), (3.527, 0.028)], 10)
        g.rod(ivory, (136.23, y, 3.418), (151.77, y, 3.418), 0.007)
        for i in range(35):
            x = 144 + (i - 17) * 0.443
            g.add(
                [blue, ivory, coral, ivory][i % 4],
                [(x - 0.182, y, 3.418), (x, y + 0.02 * sin(i), 3.147), (x + 0.182, y, 3.418)],
                [(0, 1, 2)],
            )
    g.finish("Aquatics • starting grips, deck clips, drains and backstroke flags", c)

    def lane(g):
        g.rod(a.lead, (0, -12.5, 0), (0, 12.5, 0), 0.008, flat_caps=True)
        # End sockets sit on the vertical mosaic lining at |Y| = 12.48.
        for side in (-1, 1):
            for start, end, wide, narrow in [(12.487, 12.462, 0.082, 0.076), (12.464, 12.422, 0.056, 0.027)]:
                g.rod(a.lead, (0, side * start, 0), (0, side * end, 0), wide, 12, narrow, flat_caps=True)
        for i in range(100):
            y = (i - 49.5) * 0.25
            m = coral if i < 20 or i >= 80 else (blue if i % 4 < 2 else ivory)
            # Turn the collars and barrel as one shell. Leave an exposed
            # length of cable at the two wall sockets.
            half = 0.078 if i in (0, 99) else 0.116
            if i in (0, 99):
                y += 0.038 if i == 0 else -0.038
            profile = [
                (-half, 0.056), (-half + 0.006, 0.063), (-half + 0.023, 0.053),
                (half - 0.023, 0.053), (half - 0.006, 0.063), (half, 0.056),
            ]
            g.loft(m, [[(r * cos(j * pi / 4), y + dy, -r * sin(j * pi / 4)) for j in range(8)]
                       for dy, r in profile], smooth=True)

    for i in range(5):
        k.place(c, "lane", "Aquatics • segmented lane line", (139 + i * 2.5, 57, 1.536), 0, lane)

    def ring(g):
        g.coil(coral, 0, 0, 0, 0.254, 0.056, 32)
        for i in range(4):
            angle = (2 * i + 1) * pi / 4
            for j in (-1, 0, 1):

                def edge(t, angle=angle, j=j):
                    return (0.254 * cos(angle + (j + t) * pi / 19), 0.254 * sin(angle + (j + t) * pi / 19), 0)

                g.rod(ivory, edge(-0.54), edge(0.54), 0.057, 8)
        g.coil(linen, 0, 0, 0.003, 0.331, 0.011, 24)
        g.pose(0, (0, 0, 0), (pi / 2, 0, 0))

    for s in (-1, 1):
        for y in (41.19, 62.18, 72.713):
            k.place(c, "ring", "Aquatics • float and line", (144 + 12.418 * s, y, 2.914), -s * pi / 2, ring)
            k.place(c, "bench", "Swimmers • slatted bench", (144 + 11.817 * s, y, 1.661), -s * pi / 2)
            k.place(c, ("drink", s > 0), "Swimmers • drinks bottle", (144 + 11.841 * s, y + 0.712, 2.122), 0)
    g = Unit()
    for i in range(3):
        x = 153.424 + i * 0.839
        g.rod(a.silver, (x, 73.231, 2.121), (x, 73.231, 3.163), 0.035)
        for side in (-1, 1):
            g.rod(a.lead, (x, 73.231, 2.138), (x + 0.314 * side, 73.231, 1.765), 0.024)
            g.rod(slate, (x + 0.314 * side, 73.212, 1.728), (x + 0.314 * side, 73.248, 1.728), 0.068, 12)
        for j in range(13):
            g.edge([blue, yellow, coral][i], x, 73.231, 1.859 + j * 0.063, 0.363, 0.486, 0.059, 0.057)
        g.turn(a.silver, x, 73.231, [(2.899, 0.313), (2.937, 0.313)])
    for t in (-1, 1):
        g.rod(a.silver, (154.22 + t * 0.461, 53.699, 1.661), (154.22 + t * 0.329, 53.919, 3.716), 0.032)
        g.rod(a.silver, (154.22 + t * 0.461, 55.159, 1.661), (154.22 + t * 0.329, 54.678, 3.716), 0.032)
    for i in range(6):
        g.box(blue, 154.22, 53.716 + i * 0.033, 1.915 + 0.304 * i, 0.846 - 0.032 * i, 0.184, 0.052)
    g.edge(ivory, 154.22, 54.334, 3.664, 0.941, 0.967, 0.079)
    g.edge(blue, 154.28, 54.334, 3.792, 0.539, 0.624, 0.209)
    g.edge(blue, 154.576, 54.334, 4.024, 0.071, 0.635, 0.594)
    g.finish("Swim team • kickboard trolleys and poolside chair", c)
