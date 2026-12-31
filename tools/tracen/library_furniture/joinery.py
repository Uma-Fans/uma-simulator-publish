"""Shared furniture materials, lettering, linked meshes and board profiles."""

from itertools import pairwise
from math import cos, pi, sin

from craft import Mesh, instance, mat

_parts = {}


def _place(coll, pos, a, name, key, draw, bevel=0):
    """Make the first of a design at its destination. Link subsequent copies."""
    if key not in _parts:
        g = Mesh()
        draw(g)
        _parts[key] = g.finish(name, coll, pos, a, bevel)
        return _parts[key]
    return instance(_parts[key], name, pos, a, coll)


def _local(p, angle, x, y, z):
    c, s = cos(angle), sin(angle)
    return p[0] + x * c - y * s, p[1] + x * s + y * c, p[2] + z


def _wood(name, base, highlight, axis):
    """Layer long rays and finer pores along the grain of each member."""
    m = mat("Reading room • " + name, base, 0.355, grain=1, other=highlight, bump=0.00025)
    nt = m.node_tree
    p = nt.nodes.get("Principled BSDF")
    p.inputs["Coat Weight"].default_value = 0.22
    p.inputs["Coat Roughness"].default_value = 0.27
    n = next(n for n in nt.nodes if n.type == "TEX_NOISE")
    stretch = nt.nodes.new("ShaderNodeVectorMath")
    stretch.operation = "MULTIPLY"
    stretch.location = (-845, 50)
    stretch.inputs[1].default_value = tuple(1.9 if k == axis else 64.0 for k in range(3))
    nt.links.new(n.inputs[0].links[0].from_socket, stretch.inputs[0])
    nt.links.new(stretch.outputs[0], n.inputs[0])
    n.inputs["Distortion"].default_value = 0.2
    n.inputs["Detail"].default_value = 2.5
    n.inputs["Roughness"].default_value = 0.51
    return m


maple = _wood("honey maple • boards", "b2723d", "ecba78", 0)
maple_light = _wood("honey maple • sap", "bc7d45", "f1c282", 0)
maple_end = _wood("honey maple • end rails", "b67843", "efb975", 1)
ash = _wood("white ash • quarter sawn", "975f33", "d99855", 2)
oak = _wood("chestnut • shelves", "93532e", "d69352", 0)
walnut = _wood("walnut • stretchers", "4a2117", "aa6138", 0)
walnut_end = _wood("walnut • transverse rails", "51281e", "a8562f", 1)
walnut_leg = _wood("walnut • stiles", "522114", "a05732", 2)
moss = mat("Seat • emerald wool", "0b633b", 0.64, grain=810, other="24a062", bump=0.00032)
moss.node_tree.nodes["Principled BSDF"].inputs["Sheen Weight"].default_value = 0.18
piping = mat("Seat • stitched welt", "125336", 0.45)
ink = mat("Print • midnight", "253339", 0.72)
foil = mat("Bindings • warm gold foil", "f9d996", 0.34, 0.47)
paper = mat("Pages • cotton rag", "fff4d1", 0.76, grain=910, other="fffdf3", bump=0.0001)
leaves = mat("Pages • cut edges", "dfcaa1", 0.64, grain=620, other="fff6d4", bump=0.00024)
flax = mat("Slipcases • box board", "b47d44", 0.81, grain=170, other="e6ba81", bump=0.0009)
fern = mat("Planter • new shoots", "88be3b", 0.43, grain=44, other="c5dc63")
ivy = mat("Planter • mature fronds", "218446", 0.46, grain=55, other="6bae35")
cloth = [
    mat("Bindings • " + name, shade, 0.5, grain=540, other=shade, bump=0.00028)
    for name, shade in [
        ("teal", "196060"),
        ("madder", "a43932"),
        ("sapphire", "3c6ba0"),
        ("olive", "737f39"),
        ("butter", "ebc656"),
        ("rye", "d9b47c"),
        ("arctic", "9eced1"),
        ("indigo", "2b425c"),
        ("apricot", "cf7645"),
        ("lavender", "8278af"),
        ("juniper", "377858"),
        ("linen", "f4e1b6"),
        ("claret", "753343"),
        ("coral", "de7768"),
        ("sky", "7096c6"),
    ]
]


# A three-by-five lettering grid. Strokes remain legible on small spine labels.
_strokes = {
    "A": "mdbfo gi",
    "B": "mabfhg hlnm",
    "C": "cbdjno",
    "D": "mabflnm",
    "E": "camo gi",
    "F": "mac gi",
    "G": "cbdjnolih",
    "H": "am co gi",
    "I": "ac bn mo",
    "J": "ac clnm",
    "K": "am gc ho",
    "L": "amo",
    "M": "mahco",
    "N": "maoc",
    "O": "bdjnlfb",
    "P": "mabfig",
    "Q": "bdjnlfb ho",
    "R": "mabfig ho",
    "S": "cbdhlnm",
    "T": "ac bn",
    "U": "ajnlc",
    "V": "anc",
    "W": "amhoc",
    "X": "ao cm",
    "Y": "ahc hn",
    "Z": "acmo",
    "0": "bdjnlfb jf",
    "1": "dbn mo",
    "2": "dbfhmo",
    "3": "abfhlnm",
    "4": "agi co",
    "5": "caghlnm",
    "6": "cbdjnlhg",
    "7": "acn",
    "8": "bdhlnjhfb",
    "9": "bdhifb flnm",
    "/": "mc",
    "-": "gi",
    " ": "",
}


def _type(g, m, text, center, h, u=(1, 0, 0), v=(0, 0, 1)):
    """Write directly into the mesh using a local baseline and vertical."""
    d = h / 4

    def point(x, y):
        return tuple(center[k] + d * (x * u[k] + y * v[k]) for k in range(3))

    vs, fs = [], []
    for i, c in enumerate(text):
        for line in _strokes[c].split():

            def pos(letter, i=i):
                j = ord(letter) - 97
                return j % 3 - 1 + (i - (len(text) - 1) / 2) * 3.45, 2 - j // 3

            for a, b in pairwise(line):
                x, y = pos(a)
                X, Y = pos(b)
                k = 0.186 / ((X - x) ** 2 + (Y - y) ** 2) ** 0.5
                t, r = (X - x) * k, (Y - y) * k
                # Butt the stem of 1 against its foot, without a second
                # layer of paint where the two square-ended strokes meet.
                if c == "1" and b == "n":
                    Y += 2 * k * (y - Y)
                fs.append(tuple(range(len(vs), len(vs) + 4)))
                vs.extend(
                    [
                        point(x - t + r, y - r - t),
                        point(X + t + r, Y + r - t),
                        point(X + t - r, Y + r + t),
                        point(x - t - r, y - r + t),
                    ]
                )
    g.add(m, vs, fs)


def _rings(g, m, rings, smooth=True, *, caps=(True, True), split=False):
    """Loft a profile through consistently sampled cross sections."""
    n = len(rings[0])
    end = (len(rings) - 1) * n
    faces = [(k + j, k + (j + 1) % n, k + (j + 1) % n + n, k + j + n) for k in range(0, end, n) for j in range(n)]
    if smooth:
        g.smooth.extend(range(len(g.f), len(g.f) + len(faces)))
    sections = [tuple(range(n))]
    if split:
        # Separate the small rounded returns from the rectangular load face.
        # The collision exporter can then keep that face as a single quad.
        q = n // 4
        sections = [(q - 1, q, 3 * q - 1, 3 * q), tuple(range(q, 3 * q)), (*range(3 * q, n), *range(q))]
    if caps[0]:
        faces.extend(tuple(reversed(section)) for section in sections)
    if caps[1]:
        faces.extend(tuple(end + i for i in section) for section in sections)
    g.add(m, [p for ring in rings for p in ring], faces)


def _rect(w, d, r, div=3, sides=1):
    """CCW rounded profile, optionally subdividing long edges for bent rails."""
    points = []
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        x, y = sx * (w / 2 - r), sy * (d / 2 - r)
        for j in range(div + 1):
            a = (i + j / div) * pi / 2
            points.append((x + r * cos(a), y + r * sin(a)))
        if i % 2 == 0:
            for j in range(1, sides):
                points.append((x * (1 - 2 * j / sides), sy * d / 2))
    return points


def _board(g, m, x, y, z, w, d, h, r=0.009, b=0.002, *, div=3, split=False, caps=(True, True)):
    rings = []
    for dz, t in [(-h / 2, b), (-h / 2 + b, 0), (h / 2 - b, 0), (h / 2, b)]:
        rings.append([(x + a, y + c, z + dz) for a, c in _rect(w - 2 * t, d - 2 * t, r - t, div)])
    _rings(g, m, rings, smooth=False, split=split, caps=caps)
