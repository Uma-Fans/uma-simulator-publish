"""Wall palette, chalkboard surface and moulding profiles."""

from math import cos, pi, sin, tau

from craft import glazing, mat, srgb
from mathutils import Vector


def _material(name, *args, **kwargs):
    return mat("Teaching wall   /   " + name, *args, **kwargs)


def _timber(name, light, dark, vertical=False):
    top = _material(name, light, 0.388, grain=3.77, other=dark, bump=0.00157)
    tree = top.node_tree
    noise = next(n for n in tree.nodes if n.type == "TEX_NOISE")
    stretch = tree.nodes.new("ShaderNodeVectorMath")
    stretch.operation = "MULTIPLY"
    stretch.location = (-888, 24)
    stretch.inputs[1].default_value = (17, 13, 1) if vertical else (1, 13, 17)
    tree.links.new(noise.inputs[0].links[0].from_socket, stretch.inputs[0])
    tree.links.new(stretch.outputs[0], noise.inputs[0])
    noise.inputs["Distortion"].default_value = 0.246
    return top


def _green_board():
    """Two scales of chalk residue follow broad swipes of a felt eraser."""
    m = _material("Enameled slate", "34604d", 0.79)
    tree = m.node_tree
    shader = tree.nodes.get("Principled BSDF")
    link = tree.links.new

    def node(kind, x, z):
        n = tree.nodes.new("ShaderNode" + kind)
        n.location = (x, z)
        return n

    coord = node("TexCoord", -1285, 191).outputs["Object"]
    sweep = node("VectorMath", -1005, 340)
    sweep.operation = "MULTIPLY"
    sweep.inputs[1].default_value = (0.918, 1, 4.8)
    link(coord, sweep.inputs[0])
    residue = node("TexNoise", -791, 354)
    residue.inputs["Scale"].default_value = 2.178
    residue.inputs["Detail"].default_value = 5.0
    residue.inputs["Roughness"].default_value = 0.614
    residue.inputs["Distortion"].default_value = 0.380
    link(sweep.outputs[0], residue.inputs[0])
    powder = node("TexNoise", -802, -16)
    powder.inputs["Scale"].default_value = 512
    powder.inputs["Detail"].default_value = 2
    link(coord, powder.inputs[0])
    mix = node("MixRGB", -544, 331)
    mix.inputs[0].default_value = 0.21
    link(residue.outputs["Fac"], mix.inputs[1])
    link(powder.outputs["Fac"], mix.inputs[2])
    ramp = node("ValToRGB", -350, 379)
    for i, (h, c) in enumerate([(0.24, "1f4734"), (0.56, "325746"), (0.71, "4d6b5e"), (0.91, "919d86")]):
        chip = ramp.color_ramp.elements[i] if i < 2 else ramp.color_ramp.elements.new(h)
        chip.position = h
        chip.color = srgb(c)
    link(mix.outputs[0], ramp.inputs[0])
    link(ramp.outputs[0], shader.inputs["Base Color"])
    bump = node("Bump", -401, -124)
    bump.inputs["Distance"].default_value = 0.00055
    bump.inputs["Strength"].default_value = 0.41
    link(powder.outputs[0], bump.inputs["Height"])
    link(bump.outputs[0], shader.inputs["Normal"])
    return m


slate = _green_board()
white = _material("Chalk", "fcfbef", 0.92)
coral = _material("Rose chalk", "ff8378", 0.88)
pastel = _material("Rule lines", "ced8ce", 0.8, grain=40, other="b4c8ba")
beech = _timber("Quartered oak", "d39b66", "965733")
walnut = _timber("Walnut", "965e3f", "512f23")
stile = _timber("Walnut stiles", "916348", "673123", True)
edge = _timber("Edge banding", "b27d52", "7c482e")
shadow = _material("Walnut reveal", "382221", 0.67)
brass = _material("Polished brass", "ffd569", 0.237, 0.74)
gilt = _material("Champagne gilt", "ffd987", 0.291, 0.51)
honey = _material("Lacquered brass", "b57326", 0.32, 0.52)
chrome = _material("Turned stainless steel", "d3deec", 0.234, 0.739)
steel = _material("Folded steel", "a8afbb", 0.396, 0.336, grain=51, other="aeb6c3", bump=0.00039)
pewter = _material("Recessed steel", "545963", 0.434, 0.233)
black = _material("Lock barrels", "1f2430", 0.304, 0.19)
lime = _material("Apple green lacquer", "b3d05d", 0.34, grain=67, other="abc74e", bump=0.00038)
lime_edge = _material("Apple green returns", "859837", 0.418)
sky = _material("Powder blue enamel", "86b2ca", 0.42)
navy = _material("Cotton tape", "263c57", 0.8)
felt = _material("Eraser nap", "689cbb", 0.92, grain=155, other="3f6383", bump=0.0012)
paper = _material("Warm white paper", "fffaf2", 0.869, grain=187, other="f5efe4", bump=0.0001)
mount = _material("Dove grey mat board", "d1d6dc", 0.814)
ink = _material("India ink", "23334b", 0.723)
vermilion = _material("Vermilion", "bd2e37", 0.564)
green = _material("Pine ink", "286f64", 0.655)
emerald = _material("Leaf green pin", "80c330", 0.347)
red = _material("Crimson pin", "dc4355", 0.288)
yellow = _material("Golden pin", "ffc934", 0.341)
blue = _material("Blue silk", "578dc3", 0.51)
indigo = _material("Indigo ribbon", "35478a", 0.69)
violet = _material("Katharine violet", "9771aa", 0.6)
ruby = _material("Victory ribbon", "c33743", 0.68)
rose = _material("Pink stationery", "f9deea", 0.842)
lemon = _material("Yellow stationery", "fff19f", 0.871)
mist = _material("Pale grey stock", "e4e8ef", 0.867)
glass = glazing("Teaching wall   /   bevelled cabinet glazing", "8e9bc0", 0.89)
crystal = glazing("Teaching wall   /   cut blue crystal", "60aeef", 0.37)


def _angles(n):
    return [i * tau / n for i in range(n)]


def _rounded(x, z, w, h, r, bottom=0, n=10):
    # Start on the right and wind counter-clockwise in the elevation plane.
    outline = []
    for a, dx, dz, rad in [
        (0, 1, 1, r),
        (pi / 2, -1, 1, r),
        (pi, -1, -1, bottom),
        (3 * pi / 2, 1, -1, bottom),
    ]:
        if rad == 0:
            outline.append((x + dx * w / 2, z + dz * h / 2))
        else:
            for i in range(n + 1):
                t = a + pi * 0.5 * i / n
                outline.append((x + dx * (w / 2 - rad) + rad * cos(t), z + dz * (h / 2 - rad) + rad * sin(t)))
    return outline


def _octagon(x, z, w, h, cut):
    return [
        (x + u, z + v)
        for u, v in [
            (w / 2, h / 2 - cut),
            (w / 2 - cut, h / 2),
            (-w / 2 + cut, h / 2),
            (-w / 2, h / 2 - cut),
            (-w / 2, -h / 2 + cut),
            (-w / 2 + cut, -h / 2),
            (w / 2 - cut, -h / 2),
            (w / 2, -h / 2 + cut),
        ]
    ]


def _profile(g, material, shape, steps):
    """Extrude a molding around a rectangular, octagonal or customized path."""
    loops = [[(x, -d, z) for x, z in shape(inset)] for inset, d in steps]
    n = len(loops[0])
    faces = []
    for j in range(len(loops)):
        a = j * n
        b = ((j + 1) % len(loops)) * n
        for i in range(n):
            k = (i + 1) % n
            faces.append((a + i, a + k, b + k, b + i))
    g.add(material, [v for q in loops for v in q], faces)


def _band(g, material, x, z, w, h, d, depth, thickness, cut=None):
    def shape(m):
        if cut is not None:
            return _octagon(x, z, w - m * 2, h - m * 2, cut - 0.58 * m)
        return _rounded(x, z, w - 2 * m, h - 2 * m, 0)

    _profile(
        g,
        material,
        shape,
        [
            (0, d - depth),
            (0.001, d - 0.001),
            (0.003, d),
            (thickness - 0.002, d),
            (thickness, d - 0.0015),
            (thickness, d - depth),
        ],
    )


def _curve(g, material, path, r, n=8, shut=False):
    points = [Vector(p) for p in path]
    count = len(points)
    vertices = []
    faces = []
    for i, p in enumerate(points):
        left = points[i - 1] if i or shut else p
        right = points[(i + 1) % count] if i + 1 < count or shut else p
        tangent = (right - left).normalized()
        if not i:
            v = tangent.orthogonal().normalized()
        w = tangent.cross(v).normalized()
        v = w.cross(tangent).normalized()
        for t in _angles(n):
            vertices.append(p + r * (v * cos(t) + w * sin(t)))
    for i in range(count if shut else count - 1):
        a = i * n
        b = (i + 1) % count * n
        for j in range(n):
            k = (j + 1) % n
            faces.append((a + j, a + k, b + k, b + j))
    if not shut:
        faces.extend([tuple(range(n - 1, -1, -1)), tuple(range(len(vertices) - n, len(vertices)))])
    g.add(material, vertices, faces, True)


def _bezier(p0, p1, p2, p3, n=16):
    p, q, r, s = map(Vector, (p0, p1, p2, p3))
    return [
        p * (1 - u) ** 3 + q * (3 * u * (1 - u) ** 2) + r * (3 * u * u * (1 - u)) + s * u**3
        for u in (i / n for i in range(n + 1))
    ]
