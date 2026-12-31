"""Millimetre-scale profiles, bent tube and plywood for the teaching rooms."""

from math import cos, pi, sin, tau

from craft import Mesh, mat, srgb
from mathutils import Vector


def veneer(label, axis, colours, gloss=0.36, scale=1):
    """Bend long fibres around irregular growth lines, with a separate satin clear coat."""
    m = mat(label, colours[1], gloss)
    nodes = m.node_tree.nodes
    link = m.node_tree.links.new
    shader = nodes.get("Principled BSDF")
    shader.inputs["Coat Weight"].default_value = 0.25
    shader.inputs["Coat Roughness"].default_value = 0.28

    def node(name, x, y):
        n = nodes.new("ShaderNode" + name)
        n.location = (x, y)
        return n

    def vec(op, a, b, x, y):
        v = node("VectorMath", x, y)
        v.operation = op
        link(a, v.inputs[0])
        if isinstance(b, tuple):
            v.inputs[1].default_value = b
        else:
            link(b, v.inputs[1])
        return v.outputs[0]

    def fibres(coords, freq, detail, x, y):
        n = node("TexNoise", x, y)
        link(coords, n.inputs["Vector"])
        n.inputs["Scale"].default_value = freq
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = 0.59
        return n

    tc = node("TexCoord", -2050, 390).outputs["Object"]
    salt = node("ObjectInfo", -2050, 150).outputs["Random"]
    pos = vec("ADD", tc, salt, -1840, 360)
    warp = fibres(pos, 3.9, 3.4, -1620, 90)
    ripple = vec("MULTIPLY", warp.outputs["Color"], (0.042,) * 3, -1420, 150)
    bent = vec("ADD", pos, ripple, -1220, 370)
    elongated = vec(
        "MULTIPLY", bent, tuple((3.7 if i == axis else 80.0) * scale for i in range(3)), -1030, 360
    )
    broad = fibres(elongated, 0.175, 3, -845, 695)
    fine = fibres(elongated, 1.26, 3.2, -844, 350)
    pores = fibres(elongated, 7, 2, -844, 0)

    def overlay(a, b, f, x, y):
        n = node("MixRGB", x, y)
        n.inputs[0].default_value = f
        link(a, n.inputs[1])
        link(b, n.inputs[2])
        return n.outputs[0]

    pattern = overlay(
        overlay(broad.outputs[0], fine.outputs[0], 0.59, -622, 565), pores.outputs[0], 0.19, -415, 503
    )
    ramp = node("ValToRGB", -213, 522)
    r = ramp.color_ramp
    for i, (t, c) in enumerate(zip((0.28, 0.5, 0.69), colours)):
        e = r.elements[i] if i < 2 else r.elements.new(t)
        e.position = t
        e.color = srgb(c)
    link(pattern, ramp.inputs[0])
    link(ramp.outputs[0], shader.inputs["Base Color"])
    rough = node("MapRange", -337, 188)
    rough.inputs[3].default_value = gloss - 0.115
    rough.inputs[4].default_value = gloss + 0.1
    link(fine.outputs[0], rough.inputs[0])
    link(rough.outputs[0], shader.inputs["Roughness"])
    bump = node("Bump", -110, -40)
    bump.inputs["Distance"].default_value = 0.00026
    bump.inputs["Strength"].default_value = 0.23
    link(pores.outputs[0], bump.inputs["Height"])
    link(bump.outputs[0], shader.inputs["Normal"])
    shader.location = (136, 401)
    nodes.get("Material Output").location = (484, 385)
    return m


maple = veneer("Class • steamed maple", 1, ("ae652d", "e6b366", "ffdd9b"), 0.295)
ash = veneer("Class • quartered ash", 2, ("9b5929", "d79b54", "f7cf84"))
edge = veneer("Class • exposed ply", 1, ("985c2f", "c98c4a", "ecb774"))
walnut = veneer("Class • smoked oak trim", 1, ("512711", "885433", "c28649"))
upright = veneer("Class • oak upright", 2, ("452615", "805135", "ba8657"))
alloy = mat("Class • enamelled sheet", "9ba6b9", 0.38, 0.22, grain=366, other="b7c1d2", bump=0.000081)
lip = mat("Class • folded edges", "c1c9d6", 0.32, 0.3)
inner = mat("Class • undercoat", "636f85", 0.52, 0.37)
chrome = mat("Class • satin nickel", "abb2bc", 0.255, 0.77)
dark = mat("Class • recessed fasteners", "32313a", 0.54, 0.56)
rubber = mat("Class • grey rubber feet", "54515a", 0.72, grain=240, other="817873", bump=0.00029)
brass = mat("Class • aged brass", "cf914b", 0.295, 0.69)
paper = mat("Class • uncoated paper", "fffaed", 0.81, grain=330, other="ecdfc9", bump=0.000075)
ink = mat("Class • blue-black ink", "243450", 0.67)
scar = mat("Class • rubbed edge", "f2cb86", 0.5)
lamina = mat("Class • lamination line", "965624", 0.58)


def arc_rect(w, d, r, steps=4):
    r = min(r, w * 0.495, d * 0.495)
    return [
        (a * (w * 0.5 - r) + r * cos(t), b * (d * 0.5 - r) + r * sin(t))
        for j, (a, b) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1)))
        for i in range(steps + 1)
        for t in [(j + i / steps) * pi * 0.5]
    ]


class Form(Mesh):
    def skin(self, m, rings, smooth=True, caps=True):
        n = len(rings[0])
        last = (len(rings) - 1) * n
        self.add(
            m,
            [p for ring in rings for p in ring],
            [
                (k + i, k + (i + 1) % n, k + (i + 1) % n + n, k + i + n)
                for k in range(0, last, n)
                for i in range(n)
            ],
            smooth,
        )
        if caps:
            self.add(m, rings[0] + rings[-1], [tuple(reversed(range(n))), tuple(range(n, n * 2))])

    def rounded(self, m, x, y, z, w, d, h, r=0.015, e=0.002, n=4):
        """Rolled top and bottom edges with flat cap normals."""
        e = min(e, 0.49 * h, 0.83 * r)
        profile = (
            [
                (-h / 2, e),
                (-h / 2 + e * 0.293, e * 0.293),
                (-h / 2 + e, 0),
                (h / 2 - e, 0),
                (h / 2 - 0.293 * e, 0.293 * e),
                (h / 2, e),
            ]
            if e > 0
            else [(-h / 2, 0), (h / 2, 0)]
        )
        rings = [
            [(x + a, y + b, z + t) for a, b in arc_rect(w - 2 * dr, d - 2 * dr, r - dr, n)]
            for t, dr in profile
        ]
        self.skin(m, rings)

    def pipe(self, m, points, r, n=10, *, caps=True):
        """Parallel-transport the section through the bends of a tube."""
        points = [Vector(p) for p in points]
        rings = []
        for i, p in enumerate(points):
            tangent = (points[min(len(points) - 1, i + 1)] - points[max(0, i - 1)]).normalized()
            if i == 0:
                u = tangent.orthogonal().normalized()
            u = (u - u.dot(tangent) * tangent).normalized()
            v = tangent.cross(u)
            rings.append([tuple(p + r * (cos(tau * j / n) * u + sin(tau * j / n) * v)) for j in range(n)])
        self.skin(m, rings, caps=caps)

    def stud(self, p, axis, r=0.006, *, sides=10):
        """Seat a domed fastener in a fibre washer, with a recessed drive."""
        a, v = Vector(p), Vector(axis)
        u = v.orthogonal().normalized()
        w = v.cross(u)
        # The tenons on the inside of a panel need no overlapping end discs.
        rays = [u * cos(i * tau / sides) + w * sin(i * tau / sides) for i in range(sides)]
        rings = [
            [a + v * z + t * radius * r for t in rays]
            for z, radius in [(-0.002, 1.27), (0.0008, 1.27), (0.001, 1), (0.0023, 0.76), (0.0023, 0.38)]
        ]
        # On small octagonal heads the washer seats directly against
        # the chrome shoulder, with no 0.2 mm intermediate ring.
        if sides == 8:
            del rings[1]
        self.skin(inner, rings[:-2], caps=False)
        self.skin(chrome, rings[-3:-1], caps=False)
        self.skin(chrome, rings[-2:], smooth=False, caps=False)
        drive = [point - v * 0.0004 for point in rings[-1]]
        self.skin(dark, [rings[-1], drive], caps=False)
        self.add(dark, drive, [tuple(range(len(rays)))])

    def transform(self, i, func):
        self.v[i:] = [func(*p) for p in self.v[i:]]

    def panel(self, m, x, y, z, d, h, t, r=0.01, e=0.002):
        i = len(self.v)
        self.rounded(m, 0, 0, 0, d, h, t, r, e)
        self.transform(i, lambda u, v, w: (x + w, y + u, z + v))


def bezier(a, b, c, d, count=10):
    return [
        tuple(
            (1 - t) ** 3 * A + 3 * (1 - t) ** 2 * t * B + 3 * (1 - t) * t * t * C + t**3 * D
            for A, B, C, D in zip(a, b, c, d)
        )
        for t in (i / count for i in range(count + 1))
    ]


class Pressed(Form):
    """School furniture with small rolled hems and socketed fasteners."""

    def stud(self, p, axis, r=0.006):
        super().stud(p, axis, r, sides=8)

    def rounded(self, m, x, y, z, w, d, h, r=0.015, e=0.002, n=4):
        # Keep the full rounds on contact panels. A short 45-degree fold
        # replaces the two quarter rolls on hems under the writing surface.
        if w * d < 0.04 and e > 0:
            n = 2 if r < 0.009 else 3
            e = min(e, h * 0.49, r * 0.83)
            rings = [
                [(x + a, y + b, z + dz) for a, b in arc_rect(w - 2 * t, d - 2 * t, r - t, n)]
                for dz, t in [(-h / 2, e), (-h / 2 + e, 0), (h / 2 - e, 0), (h / 2, e)]
            ]
            self.skin(m, rings)
        else:
            super().rounded(m, x, y, z, w, d, h, r, e, n)


def desk():
    """Pressed steel cheeks, scalloped knee release, hollow apron and hemmed book well."""
    g = Pressed()
    # One laminated top. The four separate boards used to export eight
    # collision planes, six of which were buried inside the worktop.
    def rim(width, depth, radius, z):
        return [(x, y, z) for x, y in arc_rect(width, depth, radius, 5)]

    base = rim(0.508, 0.785, 0.013, 0.703)
    lip_start = rim(0.512, 0.789, 0.015, 0.7135)
    band = rim(0.549, 0.819, 0.0215, 0.7226)
    shoulder = rim(0.549, 0.819, 0.0215, 0.7238)
    top = rim(0.539, 0.809, 0.0165, 0.7515)
    g.skin(maple, [shoulder, rim(0.55, 0.82, 0.022, 0.728), rim(0.55, 0.82, 0.022, 0.746),
                   rim(0.5468, 0.8168, 0.0204, 0.7499), top], caps=False)
    g.add(maple, top, [tuple(range(len(top)))])
    g.skin(edge, [lip_start, rim(0.54, 0.81, 0.016, 0.7135), rim(0.544, 0.814, 0.018, 0.7155),
                  rim(0.544, 0.814, 0.018, 0.719), band], caps=False)
    g.skin(lamina, [band, shoulder], caps=False)
    g.skin(inner, [base, rim(0.512, 0.789, 0.015, 0.705), lip_start], caps=False)
    g.add(inner, base, [tuple(reversed(range(len(base))))])
    g.panel(alloy, 0.234, 0, 0.385, 0.751, 0.637, 0.025, 0.016, 0.003)
    g.panel(lip, 0.248, 0, 0.569, 0.737, 0.016, 0.005, 0.005, 0.001)
    g.panel(inner, 0.247, 0, 0.558, 0.73, 0.003, 0.003, 0.001, 0)
    g.panel(lip, 0.247, 0, 0.078, 0.725, 0.008, 0.004, 0.002, 0.001)
    g.panel(alloy, 0.23, 0, 0.651, 0.72, 0.106, 0.04, 0.008, 0.002)
    g.rounded(alloy, -0.019, 0, 0.586, 0.456, 0.735, 0.016, 0.015, 0.002)
    g.rounded(lip, -0.247, 0, 0.585, 0.021, 0.745, 0.022, 0.007, 0.003)
    for s in (-1, 1):
        y = 0.372 * s
        # A continuous bow below the book shelf makes space for knees.
        curve = bezier((0.155, 0.065), (0.15, 0.419), (0.045, 0.441), (-0.235, 0.537), 16)
        outline = [(0.155, 0.032), (0.238, 0.032), (0.238, 0.704), (-0.235, 0.704)] + list(reversed(curve))
        g.polygon(alloy, outline, y, 0.022)
        g.rounded(lip, 0.221, y, 0.368, 0.054, 0.04, 0.68, 0.009, 0.002, 3)
        g.rounded(alloy, 0.008, y, 0.039, 0.516, 0.047, 0.035, 0.01, 0.004, 3)
        for x in (-0.24, 0.24):
            g.rounded(rubber, x, y, 0.014, 0.083, 0.058, 0.028, 0.008, 0.0025, 3)
            g.rounded(inner, x, y, 0.031, 0.064, 0.051, 0.006, 0.007, 0.001, 2)
        g.pipe(lip, [(x, y + s * 0.009, z) for x, z in curve], 0.0045, 7)
        g.box(lip, 0.195, y, 0.149, 0.066, 0.034, 0.202)
        for x, z in [(0.209, 0.119), (0.187, 0.616), (-0.193, 0.649)]:
            g.stud((x, y + s * (0.02 if x > 0.19 else 0.011), z), (0, s, 0))
        g.rod(inner, (-0.071, y, 0.665), (-0.071, s * 0.39, 0.665), 0.018, 16)
        g.rod(chrome, (-0.071, s * 0.39, 0.665), (-0.071, s * 0.397, 0.665), 0.014, 16)
        g.pipe(
            chrome,
            [(-0.071, s * 0.393, 0.665), (-0.071, s * 0.409, 0.646)]
            + [
                (-0.071, s * (0.43 - 0.021 * cos(t)), 0.631 - 0.021 * sin(t))
                for t in [i * pi / 10 for i in range(11)]
            ]
            + [(-0.071, s * 0.451, 0.637)],
            0.0047,
            8,
        )
        g.ell(inner, -0.071, s * 0.451, 0.638, 0.006, 0.006, 0.009, 8)
        g.box(inner, -0.05, s * 0.357, 0.697, 0.308, 0.009, 0.019)
        for x in [-0.193, 0.17]:
            g.stud((x, s * 0.383, 0.685), (0, s, 0), 0.005)
    return g


def chair():
    """Pressed plywood panels curved across the grain on a bent steel chassis."""
    g = Pressed()

    def seat(x, y):
        return (
            0.434
            + 0.022 * (y / 0.218) ** 2
            + 0.018 * (x / 0.218) ** 2
            - 0.025 * max(0, (x - 0.117) / 0.086) ** 2
        )

    def back(y, z):
        return -0.206 - 0.102 * (z - 0.563) + 0.041 * (y / 0.218) ** 2

    # The silhouette follows the round-headed school chair. Use a grid even
    # across the wide faces so both sides have the same shallow compound bend.
    def shell(point, nx, ny, material):
        loops = []
        for n, offset in enumerate((-0.009, 0.009)):
            vs = [point(i / nx, j / ny, offset) for j in range(ny + 1) for i in range(nx + 1)]
            fs = []
            for j in range(ny):
                for i in range(nx):
                    k = j * (nx + 1) + i
                    quad = (k, k + 1, k + nx + 2, k + nx + 1)
                    fs.append(quad if n else quad[::-1])
            g.add(material, vs, fs, True)
        for dep, shrink in [
            (-0.009, 0.003),
            (-0.007, 0),
            (-0.0045, 0),
            (-0.003, 0),
            (0.003, 0),
            (0.0045, 0),
            (0.007, 0),
            (0.009, 0.003),
        ]:
            loop = (
                [(i / nx, 0) for i in range(nx)]
                + [(1, j / ny) for j in range(ny)]
                + [(1 - i / nx, 1) for i in range(nx)]
                + [(0, 1 - j / ny) for j in range(ny)]
            )
            loops.append([point(u, v, dep, shrink) for u, v in loop])
        for j, m in enumerate([edge, edge, lamina, edge, lamina, edge, edge]):
            g.skin(m, loops[j : j + 2], True, False)

    def cushion(u, v, t, s=0.003):
        x = (2 * u - 1) * (0.204 - s)
        corner = max(0, abs(x) - 0.157)
        w = 0.178 + (0.047**2 - corner**2) ** 0.5 - s
        y = (2 * v - 1) * w
        return (x, y, seat(x, y) + t)

    def curve(u, v, t, s=0.003):
        a = (u - 0.5) * pi
        y = (0.22 - s) * sin(a)
        z0 = 0.601 + s + 0.025 * max(0, (abs(y) - 0.18) / 0.04) ** 3
        z1 = 0.741 + (0.18 - s) * cos(a)
        z = z0 + (z1 - z0) * v
        return (back(y, z) + t, y, z)

    shell(cushion, 22, 8, maple)
    # The upright generatrices are straight. Sample the curved seat more
    # densely and retain all 32 intervals around the arched back.
    shell(curve, 32, 1, ash)
    for s in [-1, 1]:
        y = 0.173 * s
        # Splayed legs, the rolled bends under the seat and replaceable glides.
        for d in (-1, 1):
            g.pipe(
                alloy,
                [(d * 0.198, 0.198 * s, 0.023), (d * 0.154, y, 0.369)]
                + [
                    (d * (0.119 + 0.035 * cos(t)), y, 0.369 + 0.035 * sin(t))
                    for t in [pi * j / 12 for j in range(1, 7)]
                ]
                + [(0, y, 0.404)],
                0.0145,
                10,
                caps=False,  # Foot in a glide, other end meets the opposite leg.
            )
            g.turn(
                rubber,
                d * 0.198,
                s * 0.198,
                [(0, 0.016), (0.004, 0.019), (0.028, 0.0184), (0.047, 0.0167), (0.05, 0.0155)],
                12, flat_caps=True,
            )
            g.turn(inner, d * 0.198, s * 0.198, [(0.027, 0.0188), (0.030, 0.0188)], 12, flat_caps=True)
        g.pipe(
            chrome,
            [(-0.14, y, 0.396), (-0.18, y, 0.398)]
            + [(-0.18 - 0.046 * sin(i * pi / 14), y, 0.444 - 0.046 * cos(i * pi / 14)) for i in range(1, 8)]
            + [(-0.226, y, 0.506), (-0.222, y, 0.645), (-0.234, y, 0.768)],
            0.0135,
            10,
        )
        for u in (-0.12, 0.12):
            g.rod(inner, (u, y, 0.401), (u, y, seat(u, y) - 0.008), 0.017, 12)
            g.stud((u, y, seat(u, y) + 0.009), (0, 0, 1))
        for z in [0.631, 0.74]:
            x = back(y, z)
            g.rod(inner, (-0.23, y, z), (x - 0.008, y, z), 0.013, 12)
            g.stud((x + 0.009, y, z), (1, 0, 0), 0.0066)
            g.stud((-0.246 if z > 0.7 else -0.236, y, z), (-1, 0, 0), 0.005)
        g.ell(chrome, -0.234, y, 0.767, 0.0135, 0.0135, 0.014, 8)
    for x in [-0.116, 0.113]:
        g.rod(alloy, (x, -0.172, 0.406), (x, 0.172, 0.406), 0.012, 12)
    return g
