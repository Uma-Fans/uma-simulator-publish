"""Exterior joinery for the residential streets. Dimensions are in metres.

A wall's local Y points outside. A single set of sections can therefore be
used on a street front, on a return or on the back of a house. Each block
remains one shared, editable mesh in both the Blender and walk scenes.
"""

from math import cos, pi, sin, tau
from random import Random

from craft import glazing, mat, srgb


def material(name, *args, **kwargs):
    return mat("Lanes • " + name, *args, **kwargs)


stone = material("Portland limestone", "f2e8d4", grain=4, other="d9cbb2", bump=0.007)
sill = material("Cast stone", "cabbab", grain=6, other="b5aea6", bump=0.005)
brick = [
    material(name, a, 0.74, grain=4, other=b, bump=0.012, coursing=(0.24, 0.082, c, 0.0052, 0.5))
    for name, a, b, c in [
        ("Amber brick", "d69a65", "b16b4a", "edd0ac"),
        ("Kiln brick", "ac6451", "894334", "e6cab7"),
        ("Buff brick", "d6bc93", "b69871", "f0e4d2"),
        ("Smoke brick", "877970", "584f4b", "c7bdb2"),
    ]
]
wood = [
    material("Cedar boards", "925331", 0.49, grain=2.2, other="bc8052"),
    material("Fumed oak", "532f24", 0.5, grain=2.4, other="844e30"),
    material("Spruce enamel", "345d58", 0.45),
    material("Marine enamel", "36506b", 0.47),
]
frames = [
    material("Ivory enamel", "f6f0db", 0.45),
    material("Painted aluminium", "344250", 0.35, 0.45),
    material("Bronze casements", "654b37", 0.38, 0.49),
]
iron = material("Iron railings", "24313c", 0.38, 0.65)
copper = material("Aged copper", "6e5344", 0.45, 0.56)
metal = material("Folded zinc", "626c74", 0.39, 0.57)
brass = material("Brass hardware", "dfa85a", 0.26, 0.76)
lantern = material("Milk glass", "ffdfac", 0.32, night=4.6)
panes = [
    material("Glazing " + str(i), colour, 0.14, 0.36)
    for i, colour in enumerate(("385364", "4b6c7c", "557283", "395667", "647985"))
]
for i, pane in enumerate(panes):
    p = pane.node_tree.nodes.get("Principled BSDF")
    p.inputs["Coat Weight"].default_value = 0.64
    if i >= 3:
        pane["night"] = (0.42, 0.83)[i - 3]
        p.inputs["Emission Color"].default_value = srgb(("ffc784", "ffdfa8")[i - 3])
glass = glazing("Lanes • Plate glazing", "7094aa", 0.69)
voile = material("Swag curtains", "c6c1ac", 0.68)
sheer = material("Voile in shade", "879798", 0.69)
soffit = material("Ash soffit", "d5b791", 0.64)
floor_tile = material(
    "Terracotta walk", "b47f62", 0.67, other="d3a37c", coursing=(0.29, 0.29, "9c8273", 0.006, 0), floor=True
)
blossoms = [material("Azalea " + str(i), c) for i, c in enumerate(("ff9978", "f8eccc", "ec7382", "bbace9"))]
leaves = [
    material("Garden leaf " + str(i), c) for i, c in enumerate(("2d5833", "45763d", "719e46", "8fa449"))
]


class Wall:
    def __init__(self, m, x, y, nx, ny):
        self.m, self.x, self.y, self.nx, self.ny = m, x, y, nx, ny

    def pt(self, u, v, z):
        return (self.x + u * abs(self.ny) + v * self.nx, self.y + u * abs(self.nx) + v * self.ny, z)

    def box(self, finish, u, v, z, w, d, h):
        self.m.block(finish, self.pt(u, v, z), (w, d, h) if self.ny else (d, w, h))

    def inset(self, finish, u, v, z, w, d, h, *, post=False):
        """Leave out the buried back of a sill, or both ends of a socketed bar."""
        front = self.rect(u, v + d / 2, z, w, h)
        back = self.rect(u, v - d / 2, z, w, h)
        faces = [(0, 1, 2, 3), (1, 5, 6, 2), (3, 7, 4, 0)]
        faces.extend([(7, 6, 5, 4)] if post else [(0, 4, 5, 1), (2, 6, 7, 3)])
        self.face(finish, front + back, faces)

    def sash_bar(self, finish, u, z, width, height, front, back):
        """Three exposed faces. Seat the ends in the sash and the web in the pane."""
        sides = [(1, 5, 6, 2), (3, 7, 4, 0)] if height > width else [(0, 4, 5, 1), (2, 6, 7, 3)]
        self.face(
            finish,
            self.rect(u, front, z, width, height) + self.rect(u, back, z, width, height),
            [(0, 1, 2, 3), *sides],
        )

    def face(self, finish, pts, faces=((0, 1, 2, 3),)):
        if self.ny > 0 or self.nx < 0:
            faces = [tuple(reversed(face)) for face in faces]
        self.m.surface(finish, [self.pt(*p) for p in pts], faces)

    def cover(self, finish, u, v, z, w, h):
        self.face(finish, self.rect(u, v, z, w, h))

    @staticmethod
    def rect(u, v, z, w, h):
        return [(u + i * w / 2, v, z + j * h / 2) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]

    def surround(self, finish, u, z, w, h, sections):
        points, faces = [], []
        for k, (inset, depth) in enumerate(sections):
            points.extend(self.rect(u, depth, z, w - 2 * inset, h - 2 * inset))
            if k:
                for i in range(4):
                    a, b = (k - 1) * 4 + i, (k - 1) * 4 + (i + 1) % 4
                    faces.append((a, b, b + 4, a + 4))
        self.face(finish, points, faces)

    def rod(self, finish, a, b, r, n=6):
        self.m.tube(finish, [self.pt(*a), self.pt(*b)], [r, r], n)

    def cap(self, finish, u, v, z, w, d, h, taper=0.07):
        # Raised weathered cap with four sloping surfaces.
        pts = [
            (u + a * (w / 2 - r), v + b * (d / 2 - r), z + dz)
            for dz, r in [(0, 0), (h, taper)]
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))
        ]
        self.face(
            finish,
            pts,
            [(1, 2, 3, 0), (7, 6, 5, 4)] + [(i + 4, (i + 1) % 4 + 4, (i + 1) % 4, i) for i in range(4)],
        )


def flowers(wall, u, z, span, seed, depth=0.28):
    """Folded leaves, star-shaped flowers and an earthenware trough."""
    r = Random(seed)
    wall.box(wood[1], u, depth, z, span, 0.253, 0.184)
    wall.box(copper, u, depth, z + 0.079, span + 0.046, 0.283, 0.048)
    wall.box(leaves[0], u, depth, z + 0.107, span - 0.043, 0.228, 0.038)
    for i in range(11):
        c = u + span * (i - 5) / 11.6
        for j in range(4):
            a = 1.57 * j + r.uniform(-0.4, 0.4)
            x, y, h = 0.167 * cos(a), 0.151 * sin(a), r.uniform(0.04, 0.2)
            wall.face(
                leaves[(i + j) % 4],
                [
                    (c, depth, z + 0.105),
                    (c + x * 0.6 + y * 0.34, depth + y * 0.6 - x * 0.34, z + h + 0.13),
                    (c + x, depth + y, z + h + 0.095),
                    (c + x * 0.6 - y * 0.34, depth + y * 0.6 + x * 0.34, z + h + 0.13),
                    (c + x * 0.58, depth + y * 0.58, z + h + 0.14),
                ],
                [(k, (k + 1) % 4, 4) for k in range(4)],
            )
        if i % 4 != 0:
            x, y, h = c + r.uniform(-0.03, 0.03), depth + r.uniform(-0.08, 0.1), z + r.uniform(0.23, 0.32)
            pts = [(x, y + 0.02, h)]
            for j in range(10):
                rad = (0.038, 0.077)[j % 2]
                pts.append(
                    (
                        x + rad * cos(tau * j / 10),
                        y + rad * sin(tau * j / 10) * 0.62,
                        h + rad * sin(tau * j / 10) * 0.79,
                    )
                )
            wall.face(blossoms[(seed + i % 2) % 4], pts, [(0, k + 1, (k + 1) % 10 + 1) for k in range(10)])


def window(wall, u, z, w, h, frame, pane, near, style, shutter=False):
    """A cast reveal behind a narrower stepped sash, with the glass set back."""
    depth = 0.119 if near else 0.107
    # On distant blocks a single splayed stone return runs right to the sash.
    # The rebate leaves 110 - 102 = 8 mm beyond each edge of the nominal opening.
    sections = (
        [(0, -0.008), (0, 0.094), (0.018, depth), (0.121, depth), (0.121, 0.018)]
        if near
        else [(0, -0.005), (0.102, depth)]
    )
    wall.surround(stone if style != 2 else sill, u, z, w + 0.22, h + 0.22, sections)
    wall.surround(frame, u, z, w + 0.016, h + 0.016, [(0, depth), (0.083, 0.131), (0.083, 0.019)])
    wall.cover(pane, u, 0.024, z, w - 0.13, h - 0.13)
    wall.inset(stone, u, 0.104, z - h / 2 - 0.071, w + 0.347, 0.344, 0.113)
    if not near:
        # Return the three exposed sides of the mullion to the opaque pane.
        # The tips tenon into the sash 5 mm beyond the clear opening.
        wall.sash_bar(frame, u, z, 0.056, h - 0.14, 0.128, 0.022)
        wall.cover(frame, u, 0.111, z + 0.196 * h, w - 0.124, 0.049)
        return
    wall.inset(sill, u, 0.049, z - h / 2 - 0.151, w + 0.156, 0.146, 0.058)
    wall.inset(stone, u, 0.084, z + h / 2 + 0.127, w + 0.301, 0.218, 0.064)
    count = 3 if w > 2.02 else 2
    for j in range(1, count):
        wall.sash_bar(frame, u + w * (j / count - 0.5), z, 0.054, h - 0.14, 0.130, 0.022)
    wall.sash_bar(frame, u, z + h * 0.227, w - 0.14, 0.051, 0.128, 0.076)
    # Model the curtains between the shadow pane and the outer reflection.
    if style != 3:
        for sign in [-1, 1]:
            outer = u + sign * (w * 0.5 - 0.06)
            for j in range(5):
                a, b = j * 0.028, (j + 1) * 0.028
                wall.face(
                    voile if j % 2 else sheer,
                    [
                        (outer - sign * w * a, 0.055, z - h * 0.5 + 0.067),
                        (outer - sign * w * b, 0.055, z - h * 0.5 + 0.067),
                        (outer - sign * w * b * 1.32, 0.043, z + h * 0.22),
                        (outer - sign * w * a * 1.32, 0.043, z + h * 0.22),
                    ],
                )
    else:
        for j in range(5):
            wall.box(soffit, u, 0.059, z + h * 0.410 - j * 0.071, w - 0.15, 0.031, 0.044)
    wall.cover(glass, u, 0.078, z, w - 0.123, h - 0.126)
    if shutter:
        for sign in (-1, 1):
            cx = u + sign * (w / 2 + 0.316)
            wall.inset(wood[style], cx, 0.062, z, 0.361, 0.139, h + 0.084)
            for j in range(9):
                wall.inset(wood[style], cx, 0.137, z + (j - 4) * h * 0.096, 0.303, 0.034, h * 0.068)


def railing(wall, u, v, z, width, near):
    for level, depth, height in ((0.146, 0.039, 0.048), (0.84, 0.061, 0.054)):
        wall.box(iron, u, v, z + level, width, depth, height)
    count = max(5, int(width / (0.169 if near else 0.39)))
    for i in range(count + 1):
        x = u + (i / count - 0.5) * (width - 0.039)
        wall.inset(iron, x, v, z + 0.414, 0.027, 0.034, 0.846, post=True)
        if near and i % 3 == 0:
            wall.box(brass, x, v, z + 0.661, 0.04, 0.045, 0.054)
    if near:
        wall.box(wood[1], u, v, z + 0.887, width + 0.043, 0.089, 0.047)
        for s in (-1, 1):
            x = u + s * (width / 2 - 0.02)
            for level in (0.146, 0.84):
                wall.box(iron, x, v / 2, z + level, 0.046, v, 0.042)
            for i in range(1, int(v / 0.158)):
                wall.inset(iron, x, v - i * 0.158, z + 0.409, 0.026, 0.028, 0.84, post=True)


def roofline(m, x, y, w, d, h, pitched, pitch, ridge, facade, roof, near, style):
    """Hips or gables, stepped slate courses, flashing, cornice and rakes."""
    X, Y = w / 2 + 0.49, d / 2 + 0.46
    base, top = h + 0.12, h + 0.12 + pitch
    m.block(soffit, (x, y, h - 0.03), (2 * X - 0.045, 2 * Y - 0.04, 0.119))
    m.block(iron, (x, y, h + 0.061), (2 * X, 2 * Y, 0.118))
    m.block(stone, (x, y, h - 0.187), (w + 0.264, d + 0.267, 0.216))
    m.block(sill, (x, y, h - 0.318), (w + 0.154, d + 0.158, 0.055))
    m.block(roof, (x, y, top + 0.006), (ridge * 2 + 0.187, 0.264, 0.163))
    m.block(metal, (x, y, top + 0.095), (ridge * 2 + 0.223, 0.207, 0.063))

    for s in (-1, 1):
        # Rise and run at the outer edges of each course are interpolated
        # together so the four slopes end on a shared hip line.
        def side_point(a, t, r=0, s=s):
            return x + a * (X + (ridge - X) * t), y + s * Y * (1 - t), base + pitch * t + r

        e, f = (1, -1) if s > 0 else (-1, 1)
        pts = [side_point(e, 0), side_point(f, 0), side_point(f, 1), side_point(e, 1)]
        m.surface(roof, pts, [(0, 1, 2, 3)])
        m.block(metal, (x, y + s * (Y + 0.051), h + 0.037), (2 * X + 0.07, 0.147, 0.117))
        m.block(roof, (x, y + s * (Y + 0.081), h + 0.108), (2 * X + 0.124, 0.155, 0.048))
        if near:
            count = round(Y / 0.327)
            for k in range(1, count):
                t = k / count
                p = [
                    side_point(i, b, r)
                    for i, b, r in [
                        (e, t, 0),
                        (f, t, 0),
                        (f, t, 0.036),
                        (e, t, 0.036),
                        (f, t + 0.042, 0),
                        (e, t + 0.042, 0),
                    ]
                ]
                m.surface(roof, p, [(0, 1, 2, 3), (3, 2, 4, 5)])
            # The tile joints run down the slope, terminating at hips.
            runs = round(X / 0.213)
            for j in range(1, runs * 2):
                u = X * (j / runs - 1)
                t = min(1, (X - abs(u) - 0.028) / (X - ridge)) if pitched else 1
                if t <= 0:
                    continue
                p = [
                    (x + u + i * 0.017, y + s * Y * (1 - b), base + pitch * b + r)
                    for b in (0, t)
                    for i, r in ((e, 0), (0, 0.029), (f, 0))
                ]
                m.surface(roof, p, [(0, 1, 4, 3), (1, 2, 5, 4)])
        q = Wall(m, x + s * X, y, s, 0)
        q.face(roof if pitched else facade, [(-Y, 0, base), (Y, 0, base), (0, ridge - X, top)], [(0, 1, 2)])
        for a in (-1, 1):
            q.rod(
                roof if pitched else stone,
                (a * (Y + 0.054), 0.034, base),
                (0, ridge - X + 0.038, top),
                0.097,
                6 if near else 4,
            )
        if pitched or not near:
            continue
        for a in (-1, 1):
            q.rod(wood[style], (a * (Y - 0.463), 0.028, base), (0, 0.028, top - 0.19), 0.059, 4)
        q.box(wood[style], 0, 0.057, base + 0.053, 2 * Y - 0.52, 0.115, 0.109)
        q.box(stone, 0, 0.042, base + 0.45, 1.19, 0.099, 0.577)
        q.box(iron, 0, 0.102, base + 0.45, 0.976, 0.048, 0.396)
        for k in range(5):
            q.box(metal, 0, 0.129, base + 0.45 + 0.075 * (k - 2), 0.958, 0.057, 0.03)
        for a in (-1, 1):
            q.box(wood[style], a * 1.274, 0.026, base + pitch * 0.323, 0.091, 0.085, 0.645 * pitch)


def porch(wall, u, edge, trim, style, near, roof):
    wall.box(floor_tile, u, 0.698, 0.259, 2.373, 1.624, 0.183)
    wall.box(sill, u, 1.588, 0.214, 2.59, 0.356, 0.101)
    wall.box(wood[1], u, 0.029, 1.54, 1.33, 0.151, 2.419)
    wall.surround(stone, u, 1.589, 1.61, 2.632, [(0, -0.02), (0.03, 0.187), (0.126, 0.187), (0.149, 0.099)])
    wall.inset(wood[style], u, 0.123, 1.539, 1.16, 0.075, 2.332)
    wall.inset(iron, u, 0.178, 1.996, 0.905, 0.06, 1.189)
    wall.cover(panes[4], u, 0.214, 1.996, 0.806, 1.091)
    for a in (-1, 1):
        wall.inset(trim, u + a * 1.012, 1.21, 1.594, 0.137, 0.152, 2.555, post=True)
        wall.box(stone, u + a * 1.012, 1.21, 0.593, 0.24, 0.251, 0.5)
        wall.box(stone, u + a * 1.012, 1.21, 2.744, 0.231, 0.247, 0.163)
    wall.box(soffit, u, 0.724, 2.855, 2.434, 1.585, 0.139)
    wall.box(roof, u, 0.72, 2.959, 2.54, 1.664, 0.093)
    if style % 2:
        wall.box(metal, u, 0.717, 3.045, 2.607, 1.74, 0.105)
        wall.cap(roof, u, 0.717, 3.097, 2.614, 1.753, 0.17, 0.294)
    else:
        wall.face(
            stone, [(u - 1.25, 1.504, 2.986), (u + 1.25, 1.504, 2.986), (u, 1.504, 3.427)], [(0, 1, 2)]
        )
        for a in (-1, 1):
            x = u + a * 1.348
            slope = [(x, -0.06, 3.025), (x, 1.587, 3.025), (u, 1.587, 3.483), (u, -0.06, 3.483)]
            wall.face(roof, slope if a < 0 else slope[::-1])
            wall.box(roof, x, 0.756, 2.992, 0.091, 1.675, 0.108)
            wall.rod(roof, (x, 1.584, 3.018), (u, 1.584, 3.477), 0.068, 4)
        wall.box(roof, u, 0.76, 3.493, 0.106, 1.735, 0.097)
        wall.box(brass, u, 1.524, 3.149, 0.155, 0.067, 0.154)
    wall.box(brass, u - 0.461, 0.215, 1.271, 0.049, 0.132, 0.341)
    wall.box(iron, u - 0.921, 0.249, 2.232, 0.219, 0.532, 0.056)
    wall.box(lantern, u - 0.921, 0.393, 2.046, 0.187, 0.196, 0.332)
    wall.box(iron, u - 0.921, 0.393, 1.875, 0.218, 0.225, 0.056)
    # On the last 47 cm the turf ends and the pavement is 57.5 mm lower.
    # Embed the path below its level while keeping the tread height at 211 mm.
    wall.box(floor_tile, u, (1.699 + edge) / 2, 0.155, 1.894, edge - 1.699, 0.112)
    if not near:
        return
    wall.box(brass, u, 0.174, 0.456, 1.082, 0.044, 0.148)
    wall.box(iron, u, 0.176, 0.986, 0.53, 0.049, 0.107)
    wall.box(brass, u, 0.205, 1.007, 0.573, 0.043, 0.061)
    for a in (-1, 1):
        wall.box(wood[style], u + a * 0.137, 0.225, 1.991, 0.039, 0.042, 1.131)
        wall.box(wood[style], u, 0.224, 1.991 + a * 0.19, 0.841, 0.035, 0.039)
        wall.box(wood[1], u + a * 0.519, 0.164, 1.315, 0.033, 0.031, 1.693)
        wall.rod(trim, (u + a * 1.01, 1.21, 2.439), (u + a * 0.626, 1.21, 2.828), 0.054, 4)
        wall.box(trim, u + a * 1.012, 1.21, 0.849, 0.266, 0.274, 0.055)
        for b in (-1, 1):
            wall.box(iron, u - 0.921 + a * 0.092, 0.393 + b * 0.097, 2.043, 0.022, 0.029, 0.321)
    wall.inset(wood[1], u + 0.915, 0.056, 1.746, 0.314, 0.133, 0.381)
    wall.inset(brass, u + 0.915, 0.131, 1.746, 0.254, 0.034, 0.299)
    wall.box(iron, u + 0.915, 0.158, 1.769, 0.181, 0.024, 0.078)
    wall.box(iron, u + 0.915, 0.161, 1.663, 0.071, 0.029, 0.045)
    wall.box(wood[1], u, 0.556, 0.36, 1.133, 0.494, 0.027)
    for k in range(6):
        wall.box(wood[0], u, 0.377 + k * 0.07, 0.376, 1.075, 0.042, 0.014)


def boundary(wall, u, edge, style, seed, near, masonry):
    """Low garden enclosure leaves a clear walk between gate piers."""
    v = edge - 1.08
    a, b = u - 1.261, u + 1.261
    for start, end in ((-6.37, a), (b, 6.37)):
        n = (end + start) * 0.5
        wall.box(masonry, n, v, 0.539, end - start, 0.257, 0.746)
        wall.box(stone, n, v, 0.956, end - start + 0.037, 0.329, 0.112)
        if near:
            wall.box(sill, n, v, 0.881, end - start + 0.019, 0.275, 0.05)
            wall.box(iron, n, v, 1.27, end - start, 0.047, 0.059)
            count = round((end - start) / 0.183)
            for k in range(count):
                x = start + (k + 0.5) * (end - start) / count
                wall.inset(iron, x, v, 1.134, 0.026, 0.033, 0.295, post=True)
                # Group forged tips in threes, stopping short of the brick piers.
                if k % 3 == 2 and min(abs(x - p) for p in (a, b, -4.99, 2.7, 5.19)) > 0.27:
                    wall.m.turn(
                        iron, *wall.pt(x, v, 0)[:2],
                        [(1.294, 0.019), (1.336, 0.041), (1.444, 0.004)], 4, smooth=False,
                    )
    for p in (a, b):
        wall.box(masonry, p, v, 0.934, 0.433, 0.439, 1.524)
        wall.box(stone, p, v, 1.659, 0.536, 0.524, 0.117)
        wall.cap(stone, p, v, 1.716, 0.556, 0.547, 0.086, 0.135)
        wall.box(sill, p, v, 0.303, 0.482, 0.457, 0.285)
    wall.box(wood[style], b, v + 0.268, 1.305, 0.413, 0.196, 0.389)
    wall.box(brass, b, v + 0.377, 1.378, 0.316, 0.043, 0.053)
    if near:
        wall.box(iron, b, v + 0.301, 1.511, 0.481, 0.269, 0.061)
        wall.box(stone, b, v + 0.369, 1.229, 0.156, 0.015, 0.055)
        wall.box(iron, a, v + 0.228, 1.299, 0.296, 0.054, 0.181)
        wall.box(brass, a, v + 0.255, 1.299, 0.268, 0.016, 0.129)
        address(wall, a, v + 0.266, 100 + seed % 900)
        wall.box(iron, a, v, 1.855, 0.277, 0.276, 0.115)
        wall.box(lantern, a, v, 2.018, 0.216, 0.222, 0.218)
        wall.cap(iron, a, v, 2.124, 0.346, 0.345, 0.131, 0.141)
        for s in (-1, 1):
            for t in (-1, 1):
                wall.box(iron, a + s * 0.106, v + t * 0.107, 2.017, 0.022, 0.021, 0.242)
        for x in [-4.99, 2.7, 5.19]:
            wall.box(masonry, x, v, 0.754, 0.234, 0.31, 1.158)
            wall.box(stone, x, v, 1.349, 0.302, 0.37, 0.085)


def dormer(m, x, y, side, d, h, pitch, roof, frame, near):
    """A small roof light whose cheeks meet the main slope below the ridge."""
    run = d / 2 + 0.46
    wall = Wall(m, x, y + side * run * 0.744, 0, side)
    base = h + 0.12 + pitch * 0.256
    eave = base + pitch * 0.463
    peak = base + pitch * 0.63
    depth = run * 0.692
    wall.box(stone, 0, -depth / 2, (base + eave) / 2 - 0.035, 1.791, depth, eave - base + 0.07)
    wall.face(stone, [(-0.89, 0, eave), (0.89, 0, eave), (0, 0, peak)], [(0, 1, 2)])
    wall.box(roof, 0, -depth * 0.5, eave - 0.021, 1.952, depth + 0.163, 0.062)
    for s in (-1, 1):
        # Closed pitched sections give the rake a visible lower return.
        # End each rake inside the ridge cap, clear of the opposing rake.
        tip = peak + 0.022 - (peak - eave + 0.025) * 0.054 / 1.018
        wall.rod(roof, (s * 1.018, 0.096, eave - 0.003), (s * 0.054, 0.096, tip), 0.055, 5)
        pts = [
            (u, v, z + r)
            for r in (-0.035, 0.035)
            for u, v, z in [
                (s * 1.012, 0.092, eave),
                (s * 1.012, -depth, eave),
                (0, -depth, peak),
                (0, 0.092, peak),
            ]
        ]
        faces = [(0, 3, 2, 1), (4, 5, 6, 7)] + [(k, (k + 1) % 4, (k + 1) % 4 + 4, k + 4) for k in range(4)]
        wall.face(roof, pts, faces if s > 0 else [tuple(reversed(f)) for f in faces])
    wall.box(roof, 0, (0.09 - depth) / 2, peak + 0.033, 0.139, depth + 0.291, 0.084)
    z = base + pitch * 0.251
    wall.surround(
        frame, 0, z, 1.339, pitch * 0.35, [(0, -0.003), (0.027, 0.105), (0.076, 0.103), (0.076, 0.024)]
    )
    wall.cover(panes[1], 0, 0.033, z, 1.219, pitch * 0.35 - 0.112)
    wall.inset(stone, 0, 0.074, z - pitch * 0.175, 1.441, 0.21, 0.068)
    if near:
        # A mitred glazing bead and a folded sill flashing on the street side.
        wall.surround(
            iron, 0, z, 1.197, pitch * 0.35 - 0.142, [(0, 0.066), (0.014, 0.053), (0.014, 0.031)]
        )
        low = z - pitch * 0.175
        wall.box(metal, 0, 0.112, low + 0.031, 1.418, 0.158, 0.016)
        wall.inset(metal, 0, 0.181, low + 0.004, 1.416, 0.014, 0.047)
        for sign in (-1, 1):
            wall.inset(metal, sign * 0.632, 0.103, z, 0.055, 0.026, 0.119)
            wall.rod(brass, (sign * 0.633, 0.109, z - 0.07), (sign * 0.633, 0.109, z + 0.07), 0.017)
    for k in (-1, 1) if near else (0,):
        wall.box(frame, k * 0.202, 0.075, z, 0.043, 0.078, pitch * 0.34)


def address(wall, u, v, number):
    """Raised enamel numerals read left to right on either side of the street."""
    bars = ("abcedf", "bc", "abdeg", "abcdg", "bcfg", "acdfg", "acdefg", "abc", "abcdefg", "abcdfg")
    for k, digit in enumerate(str(number)):
        x = u - wall.ny * (k - 1) * 0.064
        for bar in bars[int(digit)]:
            if bar in "agd":
                wall.box(iron, x, v, 1.299 + (0.041, 0, -0.041)["agd".index(bar)], 0.045, 0.014, 0.008)
            else:
                wall.box(
                    iron,
                    x + wall.ny * (0.019 if bar in "ef" else -0.019),
                    v,
                    1.299 + (0.021 if bar in "bf" else -0.021),
                    0.008,
                    0.013,
                    0.038,
                )


def build(m, x, y, w, d, h, floors, side, facade, roof, pitch, ridge, lit, near):
    seed = int((x + 37.51) * 15935 + y * 482)
    r = Random(seed)
    style, masonry, frame = r.randrange(4), r.choice(brick), r.choice(frames)
    trim = wood[style] if style != 1 else stone
    front, back = y + side * d / 2, y - side * d / 2
    wall = Wall(m, x, front, 0, side)
    rear = Wall(m, x, back, 0, -side)
    edge = 17.87 - abs(front)
    u = -0.24 * w
    bay = 0.215 * w
    bay_width = 0.441 * w
    m.block(facade, (x, y, (h + 0.16) * 0.5), (w, d, h - 0.16))
    m.block(sill, (x, y, 0.387), (w + 0.143, d + 0.143, 0.47))
    m.block(stone, (x, y, 0.656), (w + 0.213, d + 0.218, 0.081))
    if style in (0, 1):
        m.block(masonry, (x, y, 1.847), (w + 0.035, d + 0.035, 2.38))
    for k in range(1, floors):
        m.block(stone, (x, y, k * 2.93 + 0.231), (w + 0.176, d + 0.176, 0.151))
        if near:
            m.block(trim, (x, y, k * 2.93 + 0.136), (w + 0.119, d + 0.117, 0.054))
    for f in (-1, 1):
        ret = Wall(m, x + f * w / 2, y, f, 0)
        for s in (-1, 1):
            ret.box(stone, s * (d / 2 - 0.112), -0.053, (h + 0.51) / 2, 0.328, 0.222, h - 0.729)
            if near:
                for k in range(6):
                    ret.box(stone, s * (d / 2 - 0.136), -0.072, 0.857 + 0.371 * k, 0.415, 0.309, 0.316)
        if near:
            # Fan grille, louvres and condensate run in the service passage.
            ret.box(metal, 0.013, 0.217, 0.352, 1.174, 0.489, 0.352)
            ret.box(sill, 0, 0.207, 0.806, 1.079, 0.454, 0.692)
            ret.box(iron, -0.142, 0.459, 0.819, 0.652, 0.079, 0.545)
            for k in range(9):
                ret.box(sill, -0.142, 0.501, 0.82 + (k - 4) * 0.053, 0.684, 0.031, 0.021)
            ret.box(iron, 0.327, 0.443, 0.934, 0.126, 0.044, 0.065)
            ret.rod(copper, (0.6, 0.071, 0.464), (0.6, 0.071, h - 0.168), 0.029)
        for k in range(floors):
            z = 1.781 + k * 2.93

            def light(sz=lit[k][int(f > 0)]):
                return r.choice(panes[3:] if sz else panes[:3])

            if near:
                for s in (-1, 1):
                    window(
                        ret,
                        s * d * 0.234,
                        z,
                        d * (0.191 if s < 0 else 0.223),
                        1.388,
                        frame,
                        light(),
                        True,
                        (style + k) % 4,
                    )
            else:
                window(ret, 0, z, d * 0.456, 1.379, frame, light(), False, style)
            window(rear, f * w * 0.227, z, w * 0.288, 1.426, frame, light(), near, (style + k + 1) % 4)
            if f == 1 and k == 0 and near:
                flowers(rear, f * w * 0.227, z - 0.883, w * 0.24, seed + 28)
            if k == 0:
                continue
            balcony = f == 1 and k == 1
            cx = bay if balcony else f * w * 0.236
            span = 0.291 * w
            window(
                wall,
                cx,
                z - 0.133 if balcony else z,
                span,
                1.866 if balcony else 1.483,
                frame,
                light(),
                near,
                style,
                near and not balcony and style == 2 and w > 7.75,
            )
            if balcony:
                railing(wall, bay, 1.371, 3.321, bay_width - 0.079, near)
            elif near and (style + k) % 2:
                flowers(wall, cx, z - 0.922, span * 0.872, seed + k)
            else:
                wall.box(stone, cx, 0.124, z - 0.907, span + 0.211, 0.411, 0.112)
                railing(wall, cx, 0.275, z - 0.85, span + 0.079, near)
        for q in (wall, rear):
            if (q == wall and f > 0) or (q == rear and f < 0):
                if near:
                    m.tube(
                        copper,
                        [
                            q.pt(f * (w / 2 - 0.232), depth, z)
                            for depth, z in [
                                (0.221, 0.169),
                                (0.132, 0.508),
                                (0.132, h - 0.533),
                                (0.524, h - 0.024),
                            ]
                        ],
                        [0.052] * 4,
                        8,
                    )
                    for k in range(floors):
                        q.box(metal, f * (w / 2 - 0.232), 0.11, k * 2.93 + 1.947, 0.136, 0.164, 0.052)
                else:
                    q.box(metal, f * (w / 2 - 0.232), 0.093, h / 2, 0.083, 0.131, h - 0.093)

    porch(wall, u, edge, trim, style, near, roof)
    # Bay windows turn the corner. The flat roof doubles as a raised loggia.
    wall.box(masonry if style >= 2 else facade, bay, 0.664, 1.604, bay_width, 1.472, 2.894)
    wall.box(sill, bay, 0.667, 0.367, bay_width + 0.115, 1.583, 0.419)
    wall.box(stone, bay, 0.678, 3.041, bay_width + 0.224, 1.663, 0.193)
    wall.box(metal, bay, 0.707, 3.175, bay_width + 0.297, 1.744, 0.103)
    wall.box(floor_tile if floors > 1 else roof, bay, 0.713, 3.265, bay_width + 0.257, 1.713, 0.121)
    if floors == 1:
        wall.cap(roof, bay, 0.716, 3.317, bay_width + 0.268, 1.735, 0.32, 0.486)
    front_bay = Wall(m, x + bay, front + side * 1.4, 0, side)
    window(front_bay, 0, 1.847, bay_width - 0.63, 1.579, frame, r.choice(panes), near, style)
    if near:
        for sign in (-1, 1):
            end = Wall(m, x + bay + sign * bay_width / 2, front + side * 0.697, sign, 0)
            if sign == 1:
                window(end, 0, 1.847, 0.736, 1.566, frame, panes[2], True, 2)
            front_bay.box(trim, sign * (bay_width / 2 - 0.055), 0.012, 1.747, 0.141, 0.16, 2.414)
        if style != 3:
            flowers(front_bay, 0, 0.891, bay_width - 0.841, seed)
        else:
            for k in range(4):
                front_bay.box(trim, 0, 0.056, 0.681 + 0.072 * k, bay_width - 0.372, 0.08, 0.051)
        rear.box(masonry, 1.019, abs(back) - 2.34, 0.523, 5.533, 0.344, 0.712)
        rear.box(stone, 1.019, abs(back) - 2.34, 0.903, 5.648, 0.376, 0.081)
        rear.box(metal, -w / 2 + 0.688, 0.148, 1.438, 0.472, 0.249, 0.618)
        rear.box(sill, -w / 2 + 0.688, 0.273, 1.438, 0.41, 0.05, 0.548)
        rear.box(iron, -w / 2 + 0.688, 0.305, 1.56, 0.313, 0.036, 0.104)
        rear.rod(metal, (-w / 2 + 0.688, 0.17, 0.215), (-w / 2 + 0.688, 0.17, 1.248), 0.032)
        wall.box(masonry, -6.137, 8.263 - abs(front), 0.718, 0.158, 10.814, 1.121)
        wall.box(stone, -6.137, 8.263 - abs(front), 1.311, 0.236, 10.872, 0.086)
    if near:
        # Fit a second flower box to some balcony rails and stand
        # terracotta pots to the left of the porch steps.
        if floors > 1 and seed % 3 != 0:
            flowers(wall, bay + bay_width * 0.179, 4.017, 1.328, seed + 49, 1.514)
            for sign in (-1, 1):
                wall.box(iron, bay + bay_width * 0.179 + 0.424 * sign, 1.496, 3.916, 0.042, 0.34, 0.061)
        if seed % 4 != 2:
            for i in range(3):
                xpot = u - 1.488 - 0.273 * i
                depth = 1.632 + 0.147 * i
                z = 0.18
                m.turn(
                    wood[1],
                    *wall.pt(xpot, depth, z)[:2],
                    [(z, 0.103), (z + 0.226, 0.142), (z + 0.25, 0.161), (z + 0.283, 0.161)],
                    8,
                )
                m.turn(leaves[0], *wall.pt(xpot, depth, z)[:2], [(z + 0.268, 0.142), (z + 0.293, 0.143)], 8)
                for k in range(9):
                    a = 2.4 * k
                    cx, cy = xpot + 0.206 * cos(a), depth + 0.214 * sin(a)
                    wall.face(
                        leaves[k % 4],
                        [
                            (xpot, depth, z + 0.206),
                            (cx + 0.087 * sin(a), cy - 0.081 * cos(a), z + 0.41),
                            (cx, cy, z + 0.472 + 0.13 * cos(4 * a)),
                            (cx - 0.078 * sin(a), cy + 0.083 * cos(a), z + 0.422),
                        ],
                        [(0, 1, 2), (0, 2, 3)],
                    )
    if pitch > 1.63 and seed % 5 < 2:
        dormer(m, x, y, side, d, h, pitch, roof, frame, near)
    elif seed % 3 == 1:
        cx = x + w * 0.221
        cy = y - side * d * 0.149
        top = h + pitch + 0.47
        m.block(masonry, (cx, cy, (top + h) / 2), (0.666, 0.571, top - h))
        m.block(stone, (cx, cy, top - 0.017), (0.814, 0.698, 0.097))
        m.block(metal, (cx, cy, top + 0.137), (0.524, 0.424, 0.233))
        m.block(iron, (cx, cy, top + 0.268), (0.686, 0.58, 0.097))
    boundary(wall, u, edge, style, seed, near, masonry)
    roofline(m, x, y, w, d, h, ridge < w / 2 + 0.489, pitch, ridge, facade, roof, near, style)


def hedge(m, x, side, tone, near):
    """Small evergreen clumps inside garden walls, kept off the gate path."""
    wall = Wall(m, x, side * 16.187, 0, side)
    r = Random(int(x * 1421))
    for i in range(9 if near else 5):
        y = r.uniform(-0.126, 0.01)
        u = 0.613 + i * (0.587 if near else 1.096)
        size = 0.373 if near else 0.598
        top = r.uniform(1.196, 1.47)
        pts = [
            (u + cos(t * pi / 3) * scale * size, y + sin(t * pi / 3) * scale * 0.347, h)
            for h, scale in [(0.184, 0.78), (top - 0.293, 1.14), (top, 0.727)]
            for t in range(6)
        ]
        faces = [(k + j, k + (j + 1) % 6, k + (j + 1) % 6 + 6, k + j + 6) for k in (0, 6) for j in range(6)]
        faces.append(tuple(range(12, 18)))
        wall.face(leaves[(tone + i % 2) % 3], pts, [tuple(reversed(face)) for face in faces])
        if near or i % 2:
            for j in range(27 if near else 12):
                a = j * 2.4
                cx = u + cos(a) * 0.357
                cy = y + sin(a) * 0.312
                z = top - r.uniform(0.058, 0.361)
                wall.face(
                    leaves[r.randrange(4)],
                    [
                        (cx, cy, z),
                        (cx + 0.093, cy, z + 0.099),
                        (cx + 0.143 * cos(a), cy + 0.132 * sin(a), z + 0.226),
                        (cx - 0.088, cy + 0.026, z + 0.106),
                    ],
                    [(0, 1, 2), (0, 2, 3)],
                )
