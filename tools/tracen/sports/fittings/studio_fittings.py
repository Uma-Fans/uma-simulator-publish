"""Rehearsal instruments and dance studio fittings."""

from math import cos, pi, sin, tau

from craft import lamp, mat
from school_clubs.music import ink_mark, pedal
from sports.fittings.kit import (
    Unit,
    blue,
    coral,
    ice,
    ivory,
    linen,
    navy,
    padded,
    slate,
    woods,
)


def studios(k):
    a = k.a
    c = k.studio
    ebony = mat("Rehearsal • piano lacquer", "17171f", 0.157, 0.284)
    mirror = mat("Studio • silver backing", "eff9ff", 0.032, 1)
    linen_music = mat("Music • ivory stock", "fff6dd", 0.67)

    def score(g, x, y, z, width):
        for side in (-1, 1):
            xx = x + side * width * 0.252
            g.box(linen_music, xx, y, z, width * 0.495, 0.007, width * 0.706)
            for i in range(4):
                yy = z + (0.219 - i * 0.138) * width
                for j in range(5):
                    ink_mark(g, slate, xx, y - 0.004, yy + j * 0.012 * width, 0.409 * width, 0.001)
                for j in (-1, 0, 1):
                    ink_mark(g, slate, xx + width * 0.204 * j, y - 0.0041, yy + 0.024 * width, 0.00075, 0.048 * width)
                for j in range(10):
                    h = yy + 0.006 * width * ((i * 5 + side * j + j * j) % 9)
                    u = xx + (0.039 * j - 0.176) * width
                    g.add(
                        slate,
                        [(u + 0.009 * width * cos(t), y - 0.0046, h + 0.0064 * width * sin(t))
                         for t in (i * tau / 8 for i in range(8))],
                        [tuple(range(8))],
                    )
                    ink_mark(g, slate, u + 0.008 * width, y - 0.0047, h + 0.02 * width, 0.00072, 0.041 * width)
                    if j % 5 in (1, 3):
                        v = yy + 0.006 * width * ((i * 5 + side * (j - 1) + (j - 1) ** 2) % 9)
                        g.rod(
                            slate,
                            (u - 0.031 * width, y - 0.0046, v + 0.041 * width),
                            (u + 0.008 * width, y - 0.0046, h + 0.041 * width),
                            0.0011,
                            5,
                        )

    def piano(g):
        # A complete 88-note manual. White keys follow the repeating A-G sequence.
        g.edge(ebony, 0, 0.127, 0.653, 1.491, 0.361, 1.183, 0.051)
        g.edge(ebony, 0, 0.101, 1.267, 1.547, 0.49, 0.065, 0.04)
        g.edge(ebony, 0, -0.171, 0.695, 1.504, 0.402, 0.099)
        g.box(a.gold, 0, -0.056, 0.965, 1.392, 0.01, 0.009)
        g.box(a.gold, 0, -0.057, 1.209, 1.39, 0.013, 0.014)
        g.edge(ebony, 0, -0.09, 0.856, 1.398, 0.096, 0.043)
        g.box(padded, 0, -0.17, 0.79, 1.235, 0.013, 0.022)
        g.edge(ebony, 0, -0.119, 0.804, 1.243, 0.093, 0.064)
        g.rod(a.brass, (-0.609, -0.165, 0.822), (0.609, -0.165, 0.822), 0.003, 8)
        g.edge(ebony, 0, -0.111, 0.862, 0.548, 0.159, 0.021, 0.012)
        g.rod(a.brass, (-0.254, -0.186, 0.874), (0.254, -0.186, 0.874), 0.006, 10)
        for s in (-1, 1):
            for j in range(7):
                x = s * 0.56 + j * 0.013
                g.rod(a.brass, (x, -0.145, 1.239), (x + 0.012, -0.145, 1.239), 0.007)
            for u in (-0.031, 0.031):
                for x in (0.256, 0.397):
                    g.rod(a.gold, (s * 0.316, -0.055, 1.104 + u), (s * x, -0.055, 1.104), 0.0016)
            g.rod(a.gold, (s * 0.316, -0.054, 1.104), (s * 0.316, -0.059, 1.104), 0.009, 8)
        g.edge(ebony, 0, -0.07, 0.102, 0.397, 0.055, 0.078)

        for i in range(52):
            x = (i - 25.5) * 0.02355
            g.box(ivory, x, -0.264, 0.761, 0.02243, 0.171, 0.033)
            if i % 7 in (0, 2, 3, 5, 6) and i < 51:
                g.box(slate, x + 0.0118, -0.235, 0.791, 0.0125, 0.114, 0.026)
        for s in (-1, 1):
            g.edge(ebony, s * 0.673, -0.236, 0.774, 0.116, 0.282, 0.066)
            g.turn(
                ebony,
                s * 0.676,
                -0.242,
                [(0.049, 0.042), (0.093, 0.055), (0.125, 0.038), (0.565, 0.05), (0.627, 0.079), (0.655, 0.085)],
                16,
            )
            g.edge(ebony, s * 0.676, -0.039, 0.083, 0.123, 0.636, 0.069)
            for y in (-0.284, 0.196):
                x = s * 0.675
                g.rod(a.brass, (x - 0.025, y, 0.034), (x + 0.025, y, 0.034), 0.034, 12)
        for x in (-0.108, 0, 0.108):
            g.rod(a.brass, (x, -0.094, 0.104), (x, -0.104, 0.104), 0.022, 12, flat_caps=True)
            pedal(g, a.gold, x, (-0.093, 0.104), (-0.256, 0.055))
        start = len(g.v)
        score(g, 0, 0, 0, 0.408)
        g.pose(start, (0, -0.106, 1.012), (-0.208, 0, 0))
        g.edge(ebony, 0, -0.876, 0.438, 0.719, 0.372, 0.084)
        g.edge(a.brass, 0, -0.876, 0.478, 0.718, 0.371, 0.007, 0.047)
        g.edge(padded, 0, -0.876, 0.51, 0.715, 0.37, 0.06, 0.056)
        for s in (-1, 1):
            for t in (-1, 1):
                g.frustum(ebony, 0.285 * s, -0.876 + t * 0.128, 0, 0.41, 0.042, 0.042, 0.061, 0.061)
        for i in range(6):
            g.turn(ebony, (i - 2.5) * 0.105, -0.877, [(0.539, 0.006), (0.541, 0.006)], 8)

    def chair(g):
        for s in (-1, 1):
            g.rod(a.lead, (s * 0.23, -0.244, 0.008), (s * 0.206, 0.141, 0.448), 0.013)
            g.rod(a.lead, (s * 0.23, 0.244, 0.008), (s * 0.206, -0.162, 0.448), 0.013)
            g.rod(a.silver, (s * 0.206, -0.168, 0.427), (s * 0.206, -0.238, 0.926), 0.016)
            g.rod(a.silver, (-0.23, s * 0.226, 0.067), (0.23, s * 0.226, 0.067), 0.014)
        g.edge(slate, 0, 0, 0.439, 0.447, 0.395, 0.04, 0.04)
        g.edge(padded, 0, 0, 0.463, 0.443, 0.389, 0.042, 0.038)
        start = len(g.v)
        g.edge(padded, 0, 0, 0, 0.438, 0.054, 0.217, 0.022)
        g.pose(start, (0, -0.226, 0.823), (0.142, 0, 0))

    def musicstand(g):
        # Cantilever the desk towards the conductor. The tripod stays on
        # its mark and the lower edge no longer blocks the singer's shoulders.
        for j in range(3):
            t = j * tau / 3
            x, y = 0.261 * cos(t), 0.261 * sin(t)
            g.rod(slate, (0, 0, 0.147), (x, y, 0.018), 0.012)
            g.turn(slate, x, y, [(0, 0.021), (0.012, 0.021), (0.02, 0.015)], 8, flat_caps=True)
        g.turn(
            a.lead,
            0,
            0,
            [(0.054, 0.016), (0.763, 0.016), (0.779, 0.027), (0.802, 0.026), (0.804, 0.011), (0.94, 0.011)],
            10,
        )
        # Pass under the tray, then rise to the hinge on the back.
        # The pages and the tripod retain their original positions.
        g.turn(slate, 0, 0, [(0.91, 0.014), (0.916, 0.02), (0.947, 0.02), (0.952, 0.015)], 10, flat_caps=True)
        g.rod(a.lead, (0, 0, 0.934), (0, 0.199, 0.934), 0.013, 10)
        g.turn(a.lead, 0, 0.199, [(0.919, 0.011), (0.926, 0.018), (0.951, 0.018), (0.959, 0.013), (1.086, 0.013)], 10)
        g.rod(slate, (-0.04, 0.199, 1.086), (0.04, 0.199, 1.086), 0.033, 16, flat_caps=True)
        g.rod(a.lead, (-0.047, 0.199, 1.086), (0.047, 0.199, 1.086), 0.016, 8, flat_caps=True)
        start = len(g.v)
        g.edge(a.lead, 0, 0.036, 0, 0.51, 0.017, 0.35, 0.007)
        g.box(a.lead, 0, 0.0245, 0, 0.427, 0.008, 0.3)
        g.box(slate, 0, -0.008, -0.169, 0.52, 0.096, 0.021)
        g.box(slate, 0, 0.016, -0.156, 0.494, 0.042, 0.0075)
        g.rod(a.lead, (-0.259, -0.053, -0.158), (0.259, -0.053, -0.158), 0.007, 8, flat_caps=True)
        score(g, 0, 0.018, 0.002, 0.437)
        g.pose(start, (0, 0.152, 1.174), (-0.334, 0, 0))

    def portable(g):
        for side in (-1, 1):
            g.edge(a.steel, side * 1.14, 0, 0.052, 0.081, 0.837, 0.051)
            for t in (-1, 1):
                x = side * 1.14
                g.rod(slate, (x - 0.013, t * 0.293, 0.024), (x + 0.013, t * 0.293, 0.024), 0.024, 10)
            g.turn(a.lead, side * 1.14, 0, [(0.078, 0.042), (0.112, 0.04), (0.13, 0.028), (1.135, 0.028)], 10)
            g.turn(a.silver, side * 1.14, 0, [(0.784, 0.034), (0.859, 0.034), (0.866, 0.019), (1.217, 0.019)], 10)
        for h in (0.891, 1.218):
            g.rod(a.oak, (-1.391, 0, h), (1.391, 0, h), 0.036, 16)
            for s in (-1, 1):
                g.rod(a.silver, (s * 1.116, 0, h), (s * 1.179, 0, h), 0.043, 12)

    def mixer(g):
        g.edge(a.lead, 0, 0, 0.514, 1.066, 0.438, 0.909)
        for s in (-1, 1):
            for t in (-1, 1):
                x = s * 0.431
                y = t * 0.148
                g.rod(slate, (x - 0.023, y, 0.038), (x + 0.023, y, 0.038), 0.038, 10)
            g.box(a.silver, 0.51 * s, -0.226, 0.508, 0.037, 0.023, 0.874)
        g.edge(a.lead, 0, 0, 0.966, 1.119, 0.529, 0.082)
        for j in range(5):
            z = 0.281 + j * 0.127
            g.box(slate, 0, -0.226, z, 0.887, 0.024, 0.114)
            g.box(ice, 0.061, -0.241, z, 0.219, 0.009, 0.024)
            for u in range(4):
                x = -0.377 + u * 0.088
                g.rod(a.silver, (x, -0.242, z), (x, -0.268, z), 0.021)
        for i in range(14):
            x = (i - 6.5) * 0.065
            g.box(slate, x, -0.104, 1.009, 0.007, 0.214, 0.006)
            g.box(ivory, x, -0.084 + 0.069 * sin(2 * i), 1.021, 0.039, 0.026, 0.018)
            for j in range(3):
                g.turn([coral, blue, navy][j], x, 0.062 + j * 0.058, [(1.007, 0.013), (1.033, 0.013)], 10)

    # A ground-floor rehearsal room, a concert practice room above it and
    # a sunlit barre studio under the glass lantern.
    for z in (0.05, 4.378, 8.516):
        k.place(c, "sound", "Rehearsal • portable audio console", (-40.904, 176.982, z), pi / 2, mixer)
        k.place(c, "flight", "Stage • flight case", (-40.892, 175.738, z), pi / 2)
        for y in (168.62, 170.734, 173.412):
            k.place(c, "bench", "Rehearsal • rest bench", (-41.43, y, z), pi / 2)
            k.place(c, ("bag", y > 169), "Rehearsal • equipment bag", (-41.374, y + 0.61, z + 0.461), pi / 2)
            k.place(c, ("drink", y < 172), "Rehearsal • bottle", (-41.315, y + 0.156, z + 0.461), pi / 2)
        for i in range(3):
            k.place(c, ("locker", i), "Practice • shoe cupboards", (-48.499, 169.48 + i * 1.229, z), -pi / 2)
        for x in (-64.927, -57.314, -50.67):
            for y in (166.327, 176.767):
                lamp("Practice • overhead", c, (x, y, z + 3.289), 179, 254, (1, 0.941, 0.869), 3.29, "AREA")
        for side in (-1, 1):
            x = -45 + 2.854 * side
            for y in (166, 180):
                g = Unit()
                g.box(navy, x, y, z + 2.798, 0.07, 1.934, 0.351)
                g.finish("Foyer • room number", c)
                text = ("STRETCH", "PILATES", "WARM UP") if side < 0 else ("DANCE", "MUSIC", "BARRE")
                k.label(c, text[(0.05, 4.378, 8.516).index(z)], (x - side * 0.041, y, z + 2.79), 0.22, -side * pi / 2)
    k.place(c, "piano", "Rehearsal • upright piano with bench", (-36.612, 177.698, 4.378), -0.32, piano)
    for i in range(3):
        for j in range(7 + i * 2):
            t = (j - 3 - i) * 0.179
            r = 4.202 + 2.224 * i
            x = -31.871 + r * sin(t)
            y = 176.715 - r * cos(t)
            k.place(c, "choral", "Vocal ensemble • folding chair", (x, y, 4.378), t, chair)
            k.place(
                c,
                "score",
                "Vocal ensemble • reading stand",
                (x - 0.681 * sin(t), y + 0.681 * cos(t), 4.378),
                t,
                musicstand,
            )
    k.place(c, "score", "Vocal ensemble • conductor", (-31.817, 175.313, 4.378), pi)
    g = Unit()
    for z in (4.378, 8.516):
        for i in range(5):
            y = 164.913 + i * 3.612
            g.box(a.lead, -31.52, y, z + 3.584, 20.54, 0.059, 0.078)
            ceiling = 8.255 if z < 6 else 12.497 + 1.65 * max(0, 1 - ((y - 172) / 7.96) ** 2) ** 0.5
            for x0 in (-40.421, -35.954, -31.5, -27.062, -22.572):
                g.rod(a.silver, (x0, y, z + 3.619), (x0, y, ceiling), 0.012)
                g.turn(a.lead, x0, y, [(z + 3.614, 0.031), (z + 3.648, 0.03)])

            for j in range(6):
                x = -39.795 + j * 3.34
                g.turn(
                    a.lead, x, y, [(z + 3.309, 0.114), (z + 3.451, 0.121), (z + 3.503, 0.049), (z + 3.601, 0.032)], 12
                )
                g.turn(a.light, x, y, [(z + 3.291, 0.103), (z + 3.322, 0.103)], 12)
                if j % 2 == 0 and i % 2 == 0:
                    lamp("Practice • overhead", c, (x, y, z + 3.231), 133, 181, (0.979, 0.977, 0.91), 2.876, "AREA")
        for s in (-1, 1):
            bottom, top = (4.3765 if z < 6 else 8.5155), z + 0.0065
            g.box(slate, -31.5 + 7.481 * s, 178.93, (bottom + top) / 2, 0.445, 0.384, top - bottom, -0.23 * s)
            k.place(c, "monitor", "Rehearsal • amplified monitor", (-31.5 + 7.481 * s, 178.93, z), -0.23 * s)
            for i in range(4 if z > 6 else 0):
                k.place(
                    c,
                    "portable",
                    "Dance • mobile oak barre",
                    (-31.46 + (-1.5 + i) * 3.752, 172 + s * 3.511, 8.516),
                    0,
                    portable,
                )
            for i in range(3):
                x = -31.501 + s * (8.873 - i * 1.703)
                g.box(woods, x, 179.863, z + 1.665, 1.68, 0.104, 3.326)
                for j in range(13):
                    g.box(a.wood, x + (j - 6) * 0.123, 179.776, z + 1.624, 0.059, 0.096, 3.162)
        g.box(woods, -31.501, 179.854, z + 1.67, 7.843, 0.104, 3.326)
        for i in range(7):
            g.box(mirror if z > 6 else navy, -31.501 + (i - 3) * 1.113, 179.783, z + 1.609, 1.104, 0.046, 2.667)
    for i in range(8):
        k.place(
            c,
            ("locker", i),
            "Dancers • garment and bag storage",
            (-39.71 + i * 1.378, 181.176, 0.049),
            0,
            lambda g, i=i: k.locker(g, 1 + 3 * i),
        )
    for i in range(3):
        k.place(c, "bench", "Dressing • slat bench", (-38.83 + 3.421 * i, 179.087, 0.049), 0)
    for z in (0.05, 4.378, 8.516):
        for j in range(7):
            x = -66.34 + 2.649 * j
            for i in range(4):
                y = 166.028 + 3.994 * i
                for s in (-1, 1):
                    g.rod(
                        a.steel,
                        (x + 0.455 * s, y - 0.959, z + 0.138),
                        (x + 0.469 * s, y - 0.959, z + 0.138),
                        0.076,
                        12,
                    )
                    g.rod(
                        navy, (x + 0.469 * s, y - 0.959, z + 0.138), (x + 0.471 * s, y - 0.959, z + 0.138), 0.049, 12
                    )
                if (i - j) % 5 == 0:
                    k.place(c, ("drink", j % 2 > 0), "Stretch • flask", (x + 0.541, y + 0.775, z), 0)
                    g.edge(linen, x, y + 0.686, z + 0.073, 0.47, 0.306, 0.044)
        for x in (-53.08, -61.497):
            k.place(c, "portable", "Practice • movable barre", (x, 172, z), 0)
        for y in (164.307, 176.343):
            g.box(a.light, -45, y, z + 3.899, 1.614, 0.438, 0.031)
            lamp("Foyer • landing light", c, (-45, y, z + 3.792), 64, 107, (1, 0.92, 0.788), 1.854, "AREA")
    g.finish("Practice wings • acoustic slats, conditioning gear and lighting rails", c)
