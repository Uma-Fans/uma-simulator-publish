"""Materials, local mesh drafting and one cache of shared sports equipment."""

from itertools import pairwise
from math import cos, pi, sin, tau
from random import Random

from craft import Mesh, instance, mat
from mathutils import Euler, Vector
from sports.vents import louver

navy = mat("Sports kit • navy vinyl", "1c4168", 0.39, grain=374, other="2f5778", bump=0.00016)
blue = mat("Sports kit • marine blue", "3571c4", 0.32, grain=159, other="4999db", bump=0.00019)
slate = mat("Sports kit • charcoal textile", "31384c", 0.52, grain=287, other="171f2a", bump=0.00041)
linen = mat("Sports kit • terry cloth", "f1f0d7", 0.81, grain=350, other="fffbee", bump=0.0018)
yellow = mat("Sports kit • amber", "f5b233", 0.37)
coral = mat("Sports kit • scarlet", "d6423b", 0.38)
pine = mat("Sports kit • bottle green", "217253", 0.37, 0.29)
orange = mat("Basketball • pebbled leather", "bc4d1b", 0.65, grain=282, other="ee8239", bump=0.0014)
lime = mat("Tennis • pressureless felt", "d4ed32", 0.84, grain=346, other="ebff50", bump=0.0005)
tan = mat("Sports kit • leather", "ab5731", 0.44, grain=61, other="cf824a", bump=0.0003)
card = mat("Sports kit • carton", "b68a53", 0.72, grain=34, other="d7b77e", bump=0.00065)
dark = mat("Displays • smoked glass", "132330", 0.19, 0.27)
amber = mat("Amber digits", "ff8829", 0.28, glow=3.11)
ice = mat("LED strip • ice", "62eff5", 0.21, glow=2.76)
foam = mat("Molded seats • sea mist", "8ebacb", 0.42, 0.08)
pearl = mat("Molded seats • dove", "deeceb", 0.45, 0.07)
ivory = mat("Training • enameled white", "fffefa", 0.37)
green = mat("Practice • indoor plants", "47853c", 0.61, grain=22, other="86b542", bump=0.00024)
woods = mat("Ash frame • satin lacquer", "99613c", 0.37, grain=6, other="d38f56", bump=0.00041)
padded = mat("Performance • ruby wool", "672635", 0.69, grain=150, other="a83948", bump=0.00055)


class Unit(Mesh):
    """Draft in a local, upright coordinate system and transform finished subassemblies."""

    def pose(self, index, pos, rot):
        r = Euler(rot).to_matrix()
        o = Vector(pos)
        self.v[index:] = [o + r @ Vector(v) for v in self.v[index:]]

    def edge(self, m, x, y, z, w, d, h, r=0.017):
        # Small eased corners are modeled once, instead of evaluating one
        # modifier on every copy of an equipment assembly.
        r = min(r, w * 0.28, d * 0.28)
        bevel = min(r * 0.42, h * 0.24)
        rings = []
        for dz, inset in [(-h * 0.5, bevel), (-h * 0.5 + bevel, 0), (h * 0.5 - bevel, 0), (h * 0.5, bevel)]:
            points = []
            for j, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
                for k in range(4):
                    a = (j + k / 3) * pi / 2
                    points.append(
                        (
                            x + sx * (w * 0.5 - r) + (r - inset) * cos(a),
                            y + sy * (d * 0.5 - r) + (r - inset) * sin(a),
                            z + dz,
                        )
                    )
            rings.append(points)
        self.loft(m, rings)

    def loft(self, m, rings, smooth=False):
        n = len(rings[0])
        stop = (len(rings) - 1) * n
        start = len(self.f)
        fs = [(i + j, i + (j + 1) % n, i + (j + 1) % n + n, i + j + n) for i in range(0, stop, n) for j in range(n)]
        self.add(m, [v for q in rings for v in q], fs + [tuple(reversed(range(n))), tuple(range(stop, stop + n))])
        if smooth:
            self.smooth.extend(range(start, start + len(fs)))

    def tube(self, m, points, r, n=7):
        for a, b in pairwise(points):
            self.rod(m, a, b, r, n)

    def coil(self, m, x, y, z, r, t, n=24):
        self.tube(m, [(x + r * cos(i * tau / n), y + r * sin(i * tau / n), z) for i in range(n + 1)], t, 6)

    def digits(self, m, text, x, y, z, h):
        """Seven-segment text facing the negative local Y direction."""
        patterns = {
            "0": "abcdef",
            "1": "bc",
            "2": "abdeg",
            "3": "abcdg",
            "4": "bcfg",
            "5": "acdfg",
            "6": "acdefg",
            "7": "abc",
            "8": "abcdefg",
            "9": "abcdfg",
            "-": "g",
        }
        for i, char in enumerate(text):
            X = x + (i - (len(text) - 1) / 2) * 0.712 * h
            if char in (".", ":"):
                for dz in (-0.18, 0.18) if char == ":" else (-0.46,):
                    self.box(m, X, y, z + dz * h, 0.13 * h, h * 0.04, 0.13 * h)
                continue
            for letter in patterns[char]:
                u, v = ((0, 0.5), (0.25, 0.25), (0.25, -0.25), (0, -0.5), (-0.25, -0.25), (-0.25, 0.25), (0, 0))[
                    ord(letter) - 97
                ]
                self.box(
                    m, X + u * h, y, z + v * h, (0.085 if u else 0.422) * h, 0.032 * h, (0.412 if u else 0.085) * h
                )


class Kit:
    def __init__(self, a, studio):
        self.studio = studio
        self.a = a
        self.parts = {}
        self.rng = Random(19862)

    def place(self, c, key, name, p, rot=0, draw=None):
        if key not in self.parts:
            g = Unit()
            draw(g)
            self.parts[key] = g.finish(name, c, p, rot)
            return self.parts[key]
        return instance(self.parts[key], name, p, rot, c)

    def label(self, c, text, pos, size, rot=0, m=ivory):
        self.a.signage(c, "Sports • " + text, text, pos, size, rot, m)

    def chair(self, g, m):
        """Eased cantilever seat with raised back and two narrow mounting feet."""
        a = self.a
        for side in (-1, 1):
            x = side * 0.157
            g.box(a.lead, x, 0, 0.019, 0.087, 0.37, 0.038)
            g.box(a.steel, x, -0.044, 0.149, 0.045, 0.058, 0.258)
            g.rod(a.lead, (x, 0.12, 0.029), (x, -0.151, 0.289), 0.018, 7, flat_caps=True)
            for y in (-0.142, 0.142):
                g.turn(a.silver, x, y, [(0.038, 0.016), (0.045, 0.014)], 6, smooth=False)
        g.box(a.lead, 0, -0.044, 0.282, 0.369, 0.083, 0.046)
        # Seat faces +Y. Sections through the moulded shell run along X.
        profile = [
            (0.211, 0.332),
            (0.205, 0.309),
            (0.137, 0.289),
            (-0.131, 0.275),
            (-0.226, 0.341),
            (-0.269, 0.676),
            (-0.264, 0.691),
            (-0.233, 0.699),
            (-0.214, 0.683),
            (-0.184, 0.414),
            (-0.147, 0.348),
            (-0.089, 0.328),
            (0.193, 0.351),
        ]
        rings = []
        # Return the two moulded shoulders towards the middle of the
        # backrest and round off the exposed corners of the seat pan.
        for t in (-1, -0.944, -0.76, -0.4, 0, 0.4, 0.76, 0.944, 1):
            end = 0.45 * max(0, abs(t) - 0.92)
            rings.append([
                (0.229 * t, y + 0.017 * t * t - max(y, 0) * end, z + 0.027 * t * t - max(z - 0.4, 0) * end)
                for y, z in reversed(profile)
            ])
        g.loft(m, rings, smooth=True)
        g.box(a.lead, 0, -0.264, 0.644, 0.136, 0.018, 0.046)
        for x in (-0.156, 0.156):
            g.rod(a.silver, (x, -0.263, 0.604), (x, -0.212, 0.604), 0.011, 8)

    def bench(self, g):
        a = self.a
        for k in range(5):
            g.edge(woods, 0, (k - 2) * 0.092, 0.435, 2.05, 0.081, 0.052, 0.009)
        for x in (-0.819, 0.819):
            g.box(a.lead, x, 0, 0.389, 0.063, 0.439, 0.046)
            g.box(a.steel, x, 0, 0.199, 0.072, 0.226, 0.348)
            g.box(a.lead, x, 0, 0.023, 0.159, 0.473, 0.046)
            # Folded gussets spread the load across the foot. Recess the
            # mounting straps below the unchanged 461 mm slat tops.
            for y in (-0.185, 0.185):
                g.turn(a.silver, x, y, [(0.46, 0.007), (0.462, 0.007)], 8)
                g.turn(a.steel, x, y, [(0.046, 0.019), (0.055, 0.017)], 6, flat_caps=True, caps=(False, True))
            for side in (-1, 1):
                u = side * x
                rib = [(u + 0.036, 0.046), (u + 0.071, 0.046), (u + 0.036, 0.204)]
                for y in (-0.078, 0.078):
                    g.polygon(a.lead, [(side * a, h) for a, h in rib[::side]], y, 0.012)

    def bottle(self, g, m):
        a = self.a
        g.turn(
            m,
            0,
            0,
            [
                (0, 0.037),
                (0.008, 0.042),
                (0.135, 0.042),
                (0.149, 0.037),
                (0.168, 0.038),
                (0.185, 0.044),
                (0.211, 0.044),
                (0.226, 0.03),
            ],
            16,
        )
        g.turn(ivory, 0, 0, [(0.052, 0.0425), (0.072, 0.0425)], 16)
        g.turn(a.lead, 0, 0, [(0.22, 0.036), (0.237, 0.037), (0.244, 0.026), (0.248, 0.011), (0.259, 0.01)], 14)
        g.turn(a.silver, 0, 0, [(0.259, 0.01), (0.263, 0.011)], 14)

    def bag(self, g, m):
        a = self.a
        g.edge(m, 0, 0, 0.109, 0.497, 0.247, 0.208, 0.066)
        g.edge(slate, 0, 0, 0.026, 0.507, 0.257, 0.043, 0.059)
        for s in (-1, 1):
            g.edge(m, s * 0.212, 0, 0.139, 0.094, 0.252, 0.122, 0.021)
            for t in (-1, 1):
                g.box(slate, s * 0.114, t * 0.125, 0.113, 0.034, 0.007, 0.186)
                # Woven tape passes through two stamped buckles.
                g.box(a.silver, s * 0.114, t * 0.131, 0.163, 0.043, 0.005, 0.035)
                g.box(slate, s * 0.114, t * 0.134, 0.163, 0.032, 0.004, 0.027)
                g.box(a.silver, s * 0.114, t * 0.136, 0.167, 0.038, 0.003, 0.004)
                for u in (-0.01, 0.01):
                    for i in range(5):
                        g.box(linen, s * 0.114 + u, t * 0.129, 0.062 + 0.013 * i, 0.001, 0.002, 0.007)
            g.rod(a.silver, (s * 0.197, -0.126, 0.187), (s * 0.218, -0.126, 0.168), 0.005)
        for t in (-1, 1):
            g.tube(
                slate,
                [
                    (-0.114, t * 0.125, 0.189),
                    (-0.084, t * 0.09, 0.299),
                    (0.084, t * 0.09, 0.299),
                    (0.114, t * 0.125, 0.189),
                ],
                0.012,
            )
        g.box(a.silver, 0, 0, 0.214, 0.424, 0.007, 0.004)
        g.box(ivory, 0, -0.124, 0.118, 0.109, 0.004, 0.03)
        for i in range(3):
            g.box(a.lead, 0, -0.1265, 0.11 + 0.007 * i, 0.086 - 0.01 * i, 0.001, 0.002)

    def cone(self, g, m, n):
        for i in range(n):
            g.edge(m, 0, 0, 0.017 + 0.033 * i, 0.342, 0.342, 0.032, 0.041)
        g.turn(
            m, 0, 0, [(0.033 * n, 0.14), (0.05 * n, 0.137), (0.553 + n * 0.029, 0.029), (0.56 + n * 0.029, 0.018)], 20
        )
        g.turn(slate, 0, 0, [(0.56 + n * 0.029, 0.014), (0.561 + n * 0.029, 0.014)], 16)

    def ball(self, g, kind):
        m, rx, ry, rz = [
            (orange, 0.119, 0.119, 0.119),
            (linen, 0.118, 0.118, 0.118),
            (lime, 0.033, 0.033, 0.033),
            (blue, 0.21, 0.158, 0.147),
            (coral, 0.21, 0.158, 0.147),
        ][kind]
        g.ell(m, 0, 0, rz, rx, ry, rz, 16 if kind != 2 else 10)
        if kind < 2:
            for i in range(4):
                points = []
                for k in range(29):
                    t = k * tau / 28
                    a = i * pi / 4 + 0.36 * sin(2 * t) * sin(i * pi / 2)
                    points.append((rx * sin(t) * cos(a), ry * sin(t) * sin(a), rz + rz * cos(t)))
                g.tube(slate if kind == 0 else navy, points, 0.00145, 5)
        elif kind == 2:
            g.tube(
                ivory,
                [
                    (
                        rx * cos(t) * cos(0.61 * sin(2 * t)),
                        ry * sin(t) * cos(0.61 * sin(2 * t)),
                        rz * (1 + sin(0.61 * sin(2 * t))),
                    )
                    for t in (i * tau / 24 for i in range(25))
                ],
                0.0011,
                4,
            )
        else:
            for side in (-1, 1):
                g.ell(ivory, 0, 0.144 * side, rz, 0.129, 0.018, 0.068, 10)
                g.box(slate, 0, 0.162 * side, rz, 0.113, 0.003, 0.011)
                g.box(navy, 0, 0.162 * side, rz + 0.018, 0.079, 0.003, 0.007)
            g.tube(slate, [(rx * cos(i * tau / 24), ry * sin(i * tau / 24), rz) for i in range(25)], 0.002, 5)

    def locker(self, g, first=1):
        a = self.a
        g.box(a.lead, 0, 0, 0.011, 1.173, 0.503, 0.022)
        g.box(a.lead, 0, 0, 0.956, 1.2, 0.53, 1.88)
        g.box(a.steel, 0, 0, 1.914, 1.226, 0.549, 0.036)
        for i in (-1, 0, 1):
            x = i * 0.4
            g.edge(foam, x, -0.269, 0.99, 0.393, 0.033, 1.803, 0.004)
            for side in (-1, 1):
                for k in range(5):
                    louver(g, a.steel, a.lead, x, -0.2855, 0.988 + side * (0.61 + k * 0.029), 0.22)
                g.box(a.silver, x - 0.182, -0.289, 0.994 + side * 0.64, 0.017, 0.011, 0.113)
            g.box(navy, x + 0.101, -0.29, 1.014, 0.094, 0.018, 0.181)
            g.box(ivory, x, -0.289, 1.789, 0.121, 0.009, 0.042)
            g.digits(navy, f"{first + i + 1:02}", x, -0.295, 1.789, 0.027)
            g.rod(a.silver, (x + 0.102, -0.297, 1.048), (x + 0.102, -0.327, 1.048), 0.023, 12)
            g.rod(a.lead, (x + 0.102, -0.328, 1.048), (x + 0.102, -0.33, 1.048), 0.014, 10)
            g.box(a.silver, x + 0.103, -0.322, 0.97, 0.016, 0.055, 0.013)
            g.box(a.silver, x + 0.077, -0.345, 0.97, 0.073, 0.016, 0.014)

    def tap(self, g):
        a = self.a
        # Single ceramic casting, from the foot through a rolled rim to a
        # depressed drain. The vanity slab ends 810 mm above this local origin.
        profile = [
            (0.81, 0.281, 0.226, 0),
            (0.83, 0.299, 0.254, 0),
            (0.895, 0.303, 0.259, 0),
            (0.903, 0.296, 0.252, 0),
            (0.907, 0.263, 0.181, -0.043),
            (0.901, 0.249, 0.17, -0.043),
            (0.863, 0.233, 0.151, -0.043),
            (0.838, 0.195, 0.118, -0.043),
            (0.827, 0.124, 0.082, -0.043),
            (0.824, 0.029, 0.029, -0.043),
        ]
        rings = []
        for h, w, d, y in profile:
            ring = []
            for i in range(32):
                u, v = cos(i * tau / 32), sin(i * tau / 32)
                power = 0.51 if w > 0.2 else 0.96
                ring.append(
                    (w * abs(u) ** power * (1 if u >= 0 else -1), y + d * abs(v) ** power * (1 if v >= 0 else -1), h)
                )
            rings.append(ring)
        g.loft(ivory, rings, True)
        g.turn(a.silver, 0, -0.043, [(0.823, 0.031), (0.826, 0.03)], 20)
        g.turn(a.lead, 0, -0.043, [(0.826, 0.024), (0.827, 0.024)], 20)
        for i in range(4):
            g.rod(
                a.silver,
                (0, -0.043, 0.828),
                (0.024 * cos(i * pi / 2), -0.043 + 0.024 * sin(i * pi / 2), 0.828),
                0.002,
            )
        g.rod(a.lead, (0, 0.102, 0.876), (0, 0.113, 0.876), 0.009)
        g.turn(a.silver, 0, 0.185, [(0.903, 0.037), (0.923, 0.031), (1.077, 0.019)], 12)
        g.tube(a.silver, [(0, 0.184, 1.074), (0, 0.16, 1.115), (0, 0.013, 1.115), (0, -0.012, 1.078)], 0.017)
        for side in (-1, 1):
            g.turn(a.silver, 0.116 * side, 0.18, [(0.903, 0.03), (0.971, 0.025)], 10)
            g.rod(a.silver, (0.116 * side, 0.18, 0.958), (0.17 * side, 0.18, 0.958), 0.011)
            g.turn(coral if side < 0 else blue, 0.116 * side, 0.18, [(0.971, 0.021), (0.974, 0.021)], 10)
