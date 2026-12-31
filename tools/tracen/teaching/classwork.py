"""Personal effects and the front of the classroom. Desk coordinates face +X."""

from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import bpy
from craft import instance, mat, trim
from joinery import (
    Form,
    alloy,
    brass,
    chair,
    chrome,
    dark,
    desk,
    edge,
    ink,
    inner,
    lip,
    maple,
    paper,
    rubber,
    walnut,
)

flax = mat("Class • calfskin", "864324", 0.53, grain=255, other="ac6344", bump=0.00035)
thread = mat("Class • linen thread", "ebc58d", 0.72)
cloth = [
    mat("Class • canvas " + h, h, 0.65, grain=340, other=h2, bump=0.00039)
    for h, h2 in [("1b253d", "354665"), ("563036", "793d45"), ("2d4142", "425e5b")]
]
palette = [
    mat("Class • binding " + c, c, 0.51)
    for c in ("2c5986", "d8982c", "9f4543", "80a693", "434575", "f3bcac", "345c57", "f3e3c9")
]
pencilwood = mat("Class • cedar", "ddb886", 0.65)
blue = mat("Class • ruling", "88a5bd", 0.7)
chalk = mat("Class • chalk dust", "fcfaef", 0.96, grain=76, other="c8dfce", bump=0.00031)
ochre = mat("Class • yellow chalk", "ffda65", 0.95)
coral = mat("Class • pink chalk", "ffa5a2", 0.95)
jade = mat("Class • mint chalk", "97e3d7", 0.95)
graphite = mat("Class • graphite", "525757", 0.76, 0.16)
deep = mat("Class • ink well", "132f41", 0.29, 0.26)
felt = mat("Class • felt", "292e2f", 0.86, grain=300, other="58504a", bump=0.00037)
stock = {}


def place(key, make, name, coll, loc, angle=0, parent=None):
    if key in stock:
        obj = instance(stock[key], name, loc, angle, coll)
    else:
        obj = make().finish(name, coll, loc, angle)
        stock[key] = obj
    obj.parent = parent
    return obj


def alphabet():
    """Convert local type outlines once into reusable, independent ink and chalk marks."""
    paths = (
        list(Path("/System/Library/Fonts").glob("*丸*ttc"))
        + list(Path("/System/Library/Fonts").glob("*明朝*"))
        + [
            Path("/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc"),
            Path("C:/Windows/Fonts/msmincho.ttc"),
        ]
    )
    path = next(p for p in paths if p.is_file())
    f = bpy.data.fonts.load(str(path))
    face = Path("/System/Library/Fonts/Supplemental/Chalkboard.ttc")
    script = bpy.data.fonts.load(str(face)) if face.exists() else f
    cv = bpy.data.curves.new("Writing samples", "FONT")
    cv.resolution_u = 3
    o = bpy.data.objects.new("Writing samples", cv)
    bpy.context.scene.collection.objects.link(o)
    dg = bpy.context.evaluated_depsgraph_get()
    for c in sorted(
        set(
            "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.+-,/=:()π×≈月日六十七数学陸上円周長走路距離差練習記録図出席自主放課後とのさ"
        )
    ):
        if c.isspace():
            continue
        cv.font = script if ord(c) < 128 else f
        cv.body = c
        dg.update()
        ev = o.evaluated_get(dg)
        m = ev.to_mesh()
        pts = [p.co[:] for p in m.vertices]
        if pts:
            a = min(x for x, y, z in pts)
            b = max(x for x, y, z in pts)
            letters[c] = (
                [(x - (a + b) * 0.5, y) for x, y, z in pts],
                [tuple(p.vertices) for p in m.polygons],
            )
        ev.to_mesh_clear()
    bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.curves.remove(cv)
    for font in {f, script}:
        bpy.data.fonts.remove(font)


letters = {}


def write(g, m, line, base, height, vertical=False, jitter=0.028):
    """Lay the baseline across a sheet or the front board, facing a seated pupil."""
    if not letters:
        alphabet()
    rng = Random(line)
    advances = [(1 if ord(ch) > 255 else 0.46 if ch in "ijlt. :1,()/" else 0.70) * height for ch in line]
    pos = -sum(advances) / 2
    for c, w in zip(line, advances):
        pos += w / 2
        if not c.isspace():
            glyph, faces = letters[c]
            rise = rng.uniform(-jitter, jitter)
            skew = rng.uniform(-jitter, 2 * jitter)
            size = height * 1.51 * rng.uniform(1 - jitter, 1 + jitter)
            pts = []
            for u, v in glyph:
                a, b = pos + size * (u + v * skew), size * (v + rise)
                if vertical:
                    pts.append((base[0], base[1] - a, base[2] + b))
                else:
                    pts.append((base[0] + b, base[1] - a, base[2]))
            g.add(m, pts, faces)
        pos += w / 2


def spin(g, start, x, y, z, a):
    g.transform(start, lambda u, v, w: (x + cos(a) * u - sin(a) * v, y + sin(a) * u + cos(a) * v, z + w))


def book(g, x, y, z, a, cover, h=0.022, w=0.198, d=0.266):
    start = len(g.v)
    for k in (0, h - 0.002):
        g.rounded(cover, 0, 0, k + 0.001, d, w, 0.002, 0.003, 0.0006, 2)
    g.box(paper, 0, 0.001, h / 2, d - 0.006, w - 0.008, h - 0.004)
    g.rounded(cover, -d / 2 + 0.002, 0, h / 2, 0.006, w, h, 0.002, 0.0016, 3)
    for s in [-1, 1]:
        g.box(thread, -d / 2 - 0.0012, s * (w / 2 - 0.024), h / 2, 0.0005, 0.002, h - 0.003)
    g.box(paper, -d / 2 - 0.0013, w * 0.23, h / 2, 0.0006, 0.024, h - 0.005)
    for i in range(4):
        g.box(
            thread,
            -d / 2 - 0.00132,
            -w * 0.08 - i * 0.009,
            h / 2,
            0.00065,
            0.0043,
            h * (0.3 + 0.04 * (i % 3)),
        )
    spin(g, start, x, y, z, a)


def homework(n):
    g = Form()
    rng = Random(n)
    for j in range(n % 3 + 1):
        book(
            g,
            -0.056 + rng.random() * 0.041,
            0.126 + 0.038 * sin(n + j),
            0.59408 + j * 0.0221,
            rng.uniform(-0.08, 0.08),
            palette[(n + j * 3) % 8],
        )
    if n % 2:
        book(g, -0.083, -0.125, 0.59408, 0.035, palette[(n + 1) % 8], 0.018, 0.159, 0.24)
    return g


def pencil(g, x, y, z, a, m):
    start = len(g.v)

    def part(col, f, t, r, top=None, n=14):
        g.rod(col, (f, 0, 0.00385), (t, 0, 0.00385), r, n, top)

    part(dark, -0.095, -0.091, 0.00025, 0.00084)
    part(pencilwood, -0.091, -0.079, 0.00084, 0.0038)
    part(m, -0.079, 0.067, 0.00386, None, 6)
    part(brass, 0.066, 0.079, 0.00405)
    for f in [0.067, 0.069, 0.076, 0.078]:
        part(chrome, f, f + 0.00064, 0.00416)
    part(palette[5], 0.079, 0.085, 0.00382)
    for i in range(12):
        g.box(brass, 0.012 + i * 0.0027, 0, 0.00724, 0.0011, 0.0019, 0.00015)
    spin(g, start, x, y, z, a)


def eraser(g, x, y, z, a):
    start = len(g.v)
    g.rounded(paper, 0, 0, 0.0065, 0.056, 0.023, 0.013, 0.003, 0.002, 3)
    g.rounded(ink, -0.006, 0, 0.0066, 0.042, 0.024, 0.0135, 0.002, 0.0016, 3)
    g.box(palette[0], -0.014, 0, 0.01351, 0.022, 0.022, 0.00032)
    for i in range(3):
        g.box(paper, 0.005 - i * 0.0025, 0, 0.0137, 0.0011, 0.021, 0.0002)
    spin(g, start, x, y, z, a)


def satchel(n):
    """A slightly compressed canvas schoolbag hung from the J hook."""
    g = Form()
    m = cloth[n % len(cloth)]
    welt = deep if n != 1 else flax
    g.rounded(m, -0.067, 0.49, 0.37, 0.365, 0.146, 0.28, 0.047, 0.034, 6)
    g.rounded(welt, -0.067, 0.49, 0.246, 0.369, 0.15, 0.041, 0.04, 0.012, 5)
    g.rounded(m, -0.067, 0.565, 0.351, 0.311, 0.049, 0.176, 0.023, 0.014, 5)
    for i in [-1, 1]:
        # leather piped gussets, handle anchor patches and buckles
        x = -0.067 + 0.109 * i
        for y in [0.416, 0.57]:
            g.rounded(flax, x, y, 0.449, 0.034, 0.009, 0.073, 0.004, 0.003, 3)
            g.stud((x, y + 0.005, 0.433), (0, 1, 0))
            g.pipe(
                brass,
                [
                    (x + 0.016 * cos(t), y, 0.484 + 0.013 * sin(t))
                    for t in [tau * i / 16 for i in range(17)]
                ],
                0.0028,
                7,
            )
        for leather, y, reach in [(welt, 0.422, 0.126), (flax, 0.578, 0.082)]:
            curve = []
            for j in range(17):
                t = j / 16
                # The carrying strap bends more gently over the hook than at the catches.
                curve.append(
                    (
                        -0.067
                        + i * (0.109 * (1 - t) ** 3 + 0.333 * t * (1 - t) ** 2 + 0.192 * t * t * (1 - t)),
                        y + 0.009 * t + 0.013 * sin(pi * t),
                        0.49 + reach * (1 - (1 - t) ** 2),
                    )
                )
            g.pipe(leather, curve, 0.009, 12)
        for v in range(14):
            g.rod(
                flax, (x + 0.008, 0.592, 0.3 + v * 0.007), (x + 0.008, 0.592, 0.303 + v * 0.007), 0.00055, 5
            )
        g.pipe(welt, [(x, 0.592, 0.295), (x, 0.592, 0.402)], 0.0027, 7)
    for x in [-0.15, -0.067, 0.016]:
        g.rod(brass, (x, 0.59, 0.385), (x, 0.594, 0.385), 0.005, 10)
    g.box(flax, -0.067, 0.592, 0.359, 0.105, 0.009, 0.043)
    g.box(brass, -0.067, 0.597, 0.36, 0.085, 0.002, 0.025)
    g.box(m, -0.067, 0.599, 0.36, 0.073, 0.002, 0.019)
    g.pipe(
        brass,
        [
            (-0.067 + 0.012 * cos(a), 0.601, 0.361 + 0.007 * sin(a))
            for a in [pi * 0.81 + i * 0.138 * pi for i in range(11)]
        ],
        0.0014,
        6,
    )
    g.pipe(
        brass,
        [
            (-0.241, 0.49, 0.473),
            (-0.223, 0.49, 0.503),
            (-0.2, 0.49, 0.51),
            (0.068, 0.49, 0.51),
            (0.094, 0.49, 0.499),
            (0.11, 0.49, 0.473),
        ],
        0.0027,
        7,
    )
    for j in range(44):
        g.box(thread, -0.217 + j * 0.007, 0.59, 0.425, 0.0037, 0.002, 0.0013)
    g.rod(brass, (-0.16, 0.49, 0.512), (-0.184, 0.505, 0.513), 0.003, 7)
    g.pipe(flax, [(-0.184, 0.505, 0.513), (-0.227, 0.52, 0.5), (-0.241, 0.533, 0.466)], 0.005, 8)
    return g


def journal(n):
    """Two flared signatures, one open to a track-length calculation."""
    g = Form()
    z = 0.75165
    cover = palette[(3 * n + 4) % 8]
    g.rounded(cover, 0, 0, z + 0.001, 0.263, 0.368, 0.002, 0.006, 0.0007, 3)

    def page(t):
        return z + 0.010 + 0.0065 * sin(0.3 + pi * t) * pow(1 - t, 0.6) - 0.007 * pow(1 - t, 18)

    for s in [-1, 1]:

        def pos(u, v, dz=0, side=s):
            return (u, side * (0.001 + 0.179 * v), page(v) + dz)

        for j in range(12):
            u = (j % 3) * 0.00021
            g.box(
                paper,
                0,
                s * (0.091 - u),
                z + 0.00229 + j * 0.00045,
                0.255 - u,
                0.179 - 0.00013 * j,
                0.00044,
            )
        for lift in [-0.0019, -0.0011, 0]:
            verts = [pos(x, i / 36, lift) for i in range(37) for x in [-s * 0.128, s * 0.128]]
            g.add(paper, verts, [(k, k + 1, k + 3, k + 2) for k in range(0, 72, 2)], True)
        for j in range(22):
            x = 0.087 - j * 0.0094
            g.add(
                blue,
                [pos(x + u, i / 36, 0.00019) for i in range(2, 35) for u in [-0.000135, 0.000135]],
                [(k, k + 1, k + 3, k + 2) for k in range(0, 64, 2)],
            )
        g.box(palette[5], -0.01, s * 0.157, page(0.871) + 0.00015, 0.208, 0.00031, 0.00015)
        for t in [0.085, 0.92]:
            g.box(ink, 0.103, s * (0.001 + 0.179 * t), page(t) + 0.00029, 0.0007, 0.011, 0.0001)

    def words(line, x, y, h=0.007, m=ink):
        i = len(g.v)
        write(g, m, line, (x, y, 0), h, jitter=0.084)
        g.transform(i, lambda a, b, c: (a, b, page(max(0, min(0.999, (abs(b) - 0.001) / 0.179))) + 0.00046))

    def mark(m, p, r=0.00038):
        g.pipe(m, [(a, b, page(min(abs(b) / 0.179, 1)) + 0.00051) for a, b in p], r, 5)

    words("TRAINING    /    06", 0.099, 0.089, 0.006, deep)
    words("円周と走路の長さ", 0.078, 0.093, 0.008)
    words("C  =  2 π r", 0.059, 0.12)
    words("r   =   36 m", 0.04, 0.116)
    words("2 × 3.14 × 36", 0.022, 0.099)
    words("≈  226.08 m", 0.003, 0.112)
    words("R = r + 1.25", -0.026, 0.116)
    words("2 π R  -  2 π r", -0.045, 0.093)
    words("=  2 × 3.14 × 1.25", -0.064, 0.086)
    words("≈  7.85 m", -0.083, 0.114, 0.008)
    mark(palette[2], [(-0.085 - 0.00033 * sin(i * 0.52), 0.134 - i * 0.003) for i in range(20)])
    words("June   17", 0.1, -0.094, 0.0065)
    words("図   /   1", 0.078, -0.051)
    for r, m in [(0.024, ink), (0.035, palette[2])]:
        arc = [
            (0.029 + r * cos(t), -0.093 + (1 if i < 35 else -1) * 0.029 + r * sin(t))
            for i, t in enumerate([i * pi / 34 for i in range(35)] + [pi + i * pi / 34 for i in range(35)])
        ]
        mark(m, arc + [arc[0]], 0.00044)
    mark(ink, [(0.029, -0.064), (0.052, -0.064)])
    words("r", 0.035, -0.071)
    words("2 π (R - r)", -0.036, -0.085, 0.008, ink)
    words("=  2 π × 1.25", -0.055, -0.09)
    words("≈  7.85 m", -0.074, -0.087, 0.008)
    mark(
        palette[2],
        [(-0.068 + 0.013 * cos(t), -0.085 + 0.039 * sin(t)) for t in [tau * i / 34 for i in range(36)]],
        0.0005,
    )
    g.box(palette[1], 0.112, -0.145, z + 0.011, 0.075, 0.013, 0.0004)
    g.box(palette[3], -0.045, 0.174, z + 0.007, 0.019, 0.081, 0.0004)
    g.transform(0, lambda x, y, z: (x - 0.049, y + 0.012 + x * 0.077, z))
    pencil(g, -0.063, -0.227, z, 0.263, palette[1])
    eraser(g, 0.097, -0.247, z, -0.33)
    return g


def other_work(n):
    g = Form()
    z = 0.7516
    m = palette[n % 8]
    if n % 2:
        book(g, 0.021, 0.13, z, -0.104, m, 0.017)
        pencil(g, -0.022, -0.048, z, -0.17, palette[(n + 1) % 8])
        eraser(g, 0.133, -0.079, z, -0.42)
    else:
        # Canvas pencil pouch, zip, stitched pull and leather cuff
        g.rounded(cloth[n % 3], 0, 0, 0.025, 0.068, 0.213, 0.05, 0.026, 0.017, 5)
        g.pipe(
            brass,
            [
                (0, -0.105, 0.028),
                (0, -0.097, 0.048),
                (0, -0.09, 0.05),
                (0, 0.09, 0.05),
                (0, 0.097, 0.047),
                (0, 0.105, 0.029),
            ],
            0.0018,
            6,
        )
        for j in range(36):
            g.box(thread, 0, j * 0.005 - 0.088, 0.0501, 0.004, 0.001, 0.00073)
        g.rod(brass, (0, 0.078, 0.05), (-0.013, 0.064, 0.05), 0.003, 10)
        g.box(flax, -0.014, 0.051, 0.051, 0.007, 0.033, 0.002)
        spin(g, 0, 0.122, 0.126, z, -0.111)
        pencil(g, 0.069, -0.084, z, 1.15, palette[4])
    return g


def seats(coll, code, cx, z):
    rng = Random(code)
    for row in range(6):
        for col in range(6):
            n = row * 6 + col
            name = f"{code} · {n + 1:02}"
            # The windows are at the pupil's left. Allow room behind the last row.
            x = cx - 3.35 + 1.304 * row + rng.uniform(-0.023, 0.023)
            y = 123.45 + col * 1.636 + rng.uniform(-0.027, 0.027)
            angle = rng.uniform(-0.017, 0.017)
            feature = code == "1A" and (row, col) == (3, 5)
            if feature:
                x, y, angle = cx + 0.56, 131.63, -0.019
            d = place("desk", desk, name + "  /  Writing desk", coll, (x, y, z), angle)
            d["seat"] = name
            d["worktop_height"] = 0.7515
            pull = rng.uniform(0.383, 0.55)
            yaw = rng.uniform(-0.102, 0.102)
            if n in (6, 22, 27, 34) and rng.random() < 0.7:
                pull, yaw = 0.64, rng.choice((-1, 1)) * 0.2
            if feature:
                pull, yaw = 0.635, 0.167
            chair_obj = place(
                "chair",
                chair,
                name + "  /  Bentwood chair",
                coll,
                (x - pull, y + rng.uniform(-0.041, 0.041), z),
                yaw,
            )
            chair_obj["seat"] = name
            variant = rng.randrange(11)
            if rng.random() < 0.63 or feature:
                place(
                    ("shelf", variant),
                    lambda v=variant: homework(v),
                    name + "  /  Exercise books",
                    coll,
                    (0, 0, 0),
                    parent=d,
                )
            if feature or (rng.random() < 0.105 and not (code == "1A" and col < 4)):
                i = rng.randrange(3)
                place(("bag", i), lambda v=i: satchel(v), name + "  /  Satchel", coll, (0, 0, 0), parent=d)
            if feature or (n == 15 and code != "1A"):
                place(
                    "journal", lambda: journal(0), name + "  /  Geometry notes", coll, (0, 0, 0), parent=d
                )
            elif rng.random() < 0.16 and (code != "1A" or col in [0, 4, 5]):
                i = rng.randrange(6)
                place(
                    ("work", i),
                    lambda v=i: other_work(v),
                    name + "  /  Stationery",
                    coll,
                    (0, 0, 0),
                    parent=d,
                )


slate = mat("Class • slate after the sponge", "173c36", 0.79, grain=1.92, other="486a58", bump=0.00038)
dust = mat("Class • dry chalk", "729080", 0.93, grain=20, other="204d43", bump=0.00018)
cherry = mat("Class • wall clock hands", "9d3434", 0.37, 0.3)


def writing_board():
    g = Form()
    g.panel(walnut, 0, 0, 1.88, 6.078, 2.049, 0.145, 0.085, 0.009)
    g.panel(brass, -0.076, 0, 1.88, 5.98, 1.941, 0.012, 0.051, 0.003)
    g.panel(slate, -0.092, 0, 1.88, 5.96, 1.925, 0.022, 0.043, 0.003)
    g.rounded(walnut, -0.128, 0, 0.872, 0.214, 6.135, 0.049, 0.024, 0.007)
    g.rounded(alloy, -0.138, 0, 0.9, 0.179, 6.068, 0.011, 0.024, 0.002)
    g.rounded(chrome, -0.222, 0, 0.905, 0.021, 6.107, 0.029, 0.007, 0.004)
    g.rounded(inner, -0.143, 0, 0.906, 0.117, 6.022, 0.005, 0.025, 0.002)
    for j in range(6):
        g.box(lip, -0.1 - j * 0.016, 0, 0.909, 0.005, 5.978, 0.003)
    for side in (-1, 1):
        g.rounded(walnut, -0.14, side * 3.039, 0.908, 0.182, 0.043, 0.039, 0.017, 0.007, 1)
        g.rod(brass, (-0.206, side * 3.039, 0.907), (-0.232, side * 3.039, 0.907), 0.008, 8, flat_caps=True)
    for i, m in enumerate([coral, chalk, chalk, jade, ochre]):
        y = -1.1 + i * 0.157
        end = y + 0.05 + i * 0.007
        g.rod(m, (-0.159, y, 0.918), (-0.152, end, 0.918), 0.0074, 10, flat_caps=True)
        g.rod(m, (-0.152, end, 0.918), (-0.151, end + 0.005, 0.918), 0.0074, 10, 0.004, flat_caps=True)
    for s in [-1, 1]:
        g.box(walnut, -0.079, s * 2.614, 0.778, 0.11, 0.064, 0.147)
        g.rod(brass, (-0.061, s * 2.614, 0.632), (-0.19, s * 2.614, 0.858), 0.014, 12)
        for j in range(2):
            g.stud((-0.073, s * 2.975, 0.941 + j * 1.856), (-1, 0, 0))
    for y in [-2.5, 1.147]:
        g.rounded(felt, -0.158, y, 0.934, 0.095, 0.214, 0.046, 0.017, 0.006)
        g.rounded(edge, -0.158, y, 0.964, 0.099, 0.223, 0.025, 0.015, 0.005)
        # Folded leather tape with two pinned ends over the felt shoe.
        g.skin(
            flax,
            [
                [(x, y + u, z + dz) for x, dz in ((-0.173, 0.004), (-0.14, 0.004), (-0.14, 0), (-0.173, 0))]
                for u, z in ((-0.091, 0.975), (-0.077, 0.978), (-0.062, 0.995), (-0.045, 0.999),
                             (0.045, 0.999), (0.062, 0.995), (0.077, 0.978), (0.091, 0.975))
            ],
            smooth=False,
        )
        for side in (-1, 1):
            g.turn(brass, -0.1565, y + 0.082 * side, [(0.976, 0.006), (0.982, 0.006), (0.984, 0.003)], 8, flat_caps=True)
    # Two lesson lights fixed on the wall, with a rolled opal lip.
    for s in [-1, 1]:
        for off in [-0.85, 0.85]:
            g.rod(chrome, (-0.015, s * 1.49 + off, 3.18), (-0.38, s * 1.49 + off, 3.291), 0.014, 10)
        g.rounded(alloy, -0.382, s * 1.487, 3.28, 0.146, 2.44, 0.081, 0.025, 0.008)
        g.rounded(trim, -0.38, s * 1.487, 3.235, 0.119, 2.398, 0.026, 0.019, 0.006)
    return g


def lecture(n):
    g = Form()
    rng = Random(79 + n)

    def word(label, col, u, v, h):
        write(g, col, label, (-0.1043, -u, v), h, True, 0.051)

    def stroke(col, uv, w=0.0042):
        g.pipe(col, [(-0.104, -u, v + rng.uniform(-0.0016, 0.0016)) for u, v in uv], w, 6)

    def line(col, u, v, x, z, w=0.004):
        stroke(col, [(u + (x - u) * j / 16, v + (z - v) * j / 16) for j in range(17)], w)

    if n == 0:
        word("数学   /   円周と走路の長さ", chalk, -1.905, 2.542, 0.124)
        line(ochre, -2.748, 2.484, -1.019, 2.49)
        word("C  =  2 π r", ochre, -2.09, 2.156, 0.164)
        word("r = 36 m", chalk, -2.12, 1.859, 0.147)
        word("2 × 3.14 × 36", chalk, -1.92, 1.594, 0.139)
        word("≈  226.08 m", chalk, -1.891, 1.291, 0.165)
        for r, m in [(0.314, chalk), (0.424, coral)]:
            arc = [
                (0.326 * cos(t) + (0.47 if i < 43 else -0.47), 2.127 + r * sin(t))
                for i, t in enumerate(
                    [pi * i / 42 - pi / 2 for i in range(43)] + [pi / 2 + pi * i / 42 for i in range(43)]
                )
            ]
            arc = [
                ((r / 0.326) * (u - 0.47) + 0.47 if i < 43 else (r / 0.326) * (u + 0.47) - 0.47, v)
                for i, (u, v) in enumerate(arc)
            ]
            stroke(m, arc + [arc[0]], 0.0059)
        line(jade, -0.47, 2.127, -0.47, 2.44)
        line(jade, -0.47, 2.127, -0.91, 2.127)
        word("r", jade, -0.389, 2.26, 0.132)
        word("R", jade, -0.686, 2.013, 0.124)
        word("R = r + 1.25 m", chalk, -0.05, 1.364, 0.137)
        word("距離の差", ochre, 1.821, 2.54, 0.154)
        line(ochre, 1.43, 2.482, 2.191, 2.49)
        word("2 π (R - r)", chalk, 1.748, 2.131, 0.149)
        word("=  2 π × 1.25", chalk, 1.788, 1.839, 0.149)
        word("≈  7.85 m", ochre, 1.721, 1.408, 0.169)
        stroke(
            coral,
            [
                (1.752 + 0.782 * cos(t), 1.459 + 0.213 * sin(t) + 0.034 * cos(t))
                for t in [pi * j / 20 for j in range(43)]
            ],
        )
    else:
        word("放課後", chalk, -1.953, 2.435, 0.162)
        line(ochre, -2.39, 2.382, -1.49, 2.381)
        word("陸上    自主練習", chalk, -1.348, 1.981, 0.156)
        word("16 : 30", jade, -0.419, 1.49, 0.158)
    line(chalk, 2.636, 1.013, 2.636, 2.724, 0.0033)
    for i, c in enumerate("六月十七日"):
        word(c, chalk, 2.794, 2.531 - i * 0.152, 0.11)
    for i in range(215):
        g.ell(
            rng.choice([dust, chalk, ochre]),
            rng.uniform(-0.18, -0.087),
            rng.uniform(-2.93, 2.93),
            0.913,
            rng.uniform(0.0005, 0.0029),
            rng.uniform(0.001, 0.005),
            0.0015,
            4,
        )
    return g


def clock():
    g = Form()

    def bezel(col, profile, n=48):
        start = len(g.v)
        g.turn(col, 0, 0, profile, n, flat_caps=True)
        g.transform(start, lambda u, v, w: (-w, -u, 3.656 + v))

    bezel(walnut, [(0, 0.279), (0.009, 0.292), (0.071, 0.292), (0.084, 0.285), (0.089, 0.274)])
    bezel(brass, [(0.088, 0.279), (0.099, 0.277), (0.104, 0.268), (0.104, 0.261), (0.098, 0.256)])
    bezel(paper, [(0.095, 0.258), (0.099, 0.258)])
    for i in range(60):
        a = i * tau / 60
        # Printed ticks need no hidden sidewalls.
        inner_radius, w = (0.211, 0.0043) if i % 5 == 0 else (0.232, 0.00135)
        g.add(
            ink,
            [(-0.100, -r * sin(a) + v * cos(a), 3.656 + r * cos(a) + v * sin(a))
             for r, v in ((inner_radius, -w), (0.243, -w), (0.243, w), (inner_radius, w))],
            [(0, 1, 2, 3)],
        )
        if i % 5 == 0:
            write(
                g, ink, str(i // 5 or 12), (-0.101, -0.18 * sin(a), 3.636 + 0.18 * cos(a)), 0.045, True, 0
            )
    for i, (a, r, w, m) in enumerate(
        [
            ((10 + 8 / 60) * pi / 6, 0.135, 0.009, ink),
            (8 * pi / 30, 0.193, 0.006, ink),
            (32 * pi / 30, 0.204, 0.0028, cherry),
        ]
    ):
        g.rod(
            m,
            (-0.106 - 0.01 * i, 0.031 * sin(a), 3.656 - 0.031 * cos(a)),
            (-0.106 - 0.01 * i, -r * sin(a), 3.656 + r * cos(a)),
            w,
            9,
            w * 0.55,
        )
    bezel(brass, [(0.099, 0.016), (0.127, 0.016), (0.133, 0.012), (0.136, 0.005)], 16)
    return g


def teacher_desk():
    """Rounded solid nosing and a powder-coated lectern base with stationery drawers."""
    g = Form()
    g.rounded(maple, 0, 0, 0.885, 0.735, 1.721, 0.067, 0.047, 0.016, 6)
    g.rounded(edge, 0, 0, 0.85, 0.697, 1.686, 0.019, 0.038, 0.008)
    g.rounded(dark, 0, 0, 0.837, 0.675, 1.65, 0.01, 0.019, 0.002)
    g.panel(inner, -0.284, 0, 0.485, 1.529, 0.679, 0.036, 0.031, 0.006)
    g.panel(alloy, -0.303, 0, 0.498, 1.464, 0.598, 0.012, 0.034, 0.004)
    g.panel(inner, -0.312, 0, 0.57, 0.358, 0.135, 0.008, 0.027, 0.002)
    g.panel(brass, -0.318, 0, 0.57, 0.329, 0.109, 0.006, 0.017, 0.001)
    g.panel(ink, -0.322, 0, 0.57, 0.318, 0.099, 0.004, 0.015, 0.001)
    write(g, thread, "TRACEN", (-0.325, 0, 0.546), 0.055, True, 0)
    for s in (-1, 1):
        g.rounded(inner, 0, s * 0.761, 0.437, 0.63, 0.062, 0.78, 0.016, 0.006)
        g.rounded(alloy, 0, s * 0.766, 0.475, 0.643, 0.066, 0.713, 0.014, 0.005)
        g.rounded(inner, 0, s * 0.77, 0.046, 0.697, 0.078, 0.045, 0.017, 0.004)
        for t in (-1, 1):
            g.rounded(rubber, t * 0.253, s * 0.772, 0.014, 0.143, 0.081, 0.028, 0.012, 0.004, 3)
            g.rounded(lip, t * 0.311, s * 0.763, 0.445, 0.019, 0.049, 0.736, 0.006, 0.003)
    g.rounded(inner, 0.021, 0.531, 0.481, 0.581, 0.394, 0.689, 0.018, 0.004)
    for i in range(3):
        z = 0.25 + i * 0.227
        g.panel(alloy, 0.317, 0.531, z, 0.372, 0.213, 0.027, 0.018, 0.004)
        g.panel(inner, 0.332, 0.531, z + 0.038, 0.168, 0.037, 0.007, 0.012, 0.001)
        g.panel(chrome, 0.339, 0.531, z + 0.054, 0.173, 0.014, 0.022, 0.006, 0.002)
        g.stud((0.329, 0.663, z + 0.058), (1, 0, 0), 0.009)
    g.rounded(alloy, 0.022, -0.193, 0.763, 0.578, 1.034, 0.124, 0.009, 0.003)
    g.panel(inner, 0.311, -0.193, 0.763, 0.811, 0.102, 0.019, 0.009, 0.004)
    g.panel(chrome, 0.339, -0.193, 0.78, 0.186, 0.022, 0.031, 0.009, 0.002)
    return g


def register():
    g = Form()
    book(g, 0.086, 0.013, 0, -0.03, cloth[0], 0.035, 0.311, 0.342)
    g.box(brass, 0.112, 0.011, 0.03534, 0.084, 0.223, 0.0006, -0.03)
    g.box(cloth[0], 0.112, 0.011, 0.0357, 0.077, 0.213, 0.0002, -0.03)
    write(g, thread, "出席記録", (0.099, 0.01, 0.036), 0.032, False, 0)
    pencil(g, 0.12, -0.235, 0, 0.777, palette[2])
    x, y = -0.066, 0.596
    g.turn(
        flax,
        x,
        y,
        [(0, 0.055), (0.007, 0.058), (0.11, 0.057), (0.113, 0.053), (0.112, 0.047), (0.011, 0.047)],
        36,
    )
    g.turn(brass, x, y, [(0.103, 0.0575), (0.107, 0.0575)], 36)
    for i in range(6):
        a = tau * i / 6
        p = (x + 0.058 * cos(a), y + 0.058 * sin(a), 0.147 + (i % 3) * 0.016)
        g.rod(palette[i], (x + 0.012 * cos(a), y + 0.012 * sin(a), 0.012), p, 0.005, 7)
        g.rod(brass, p, (p[0], p[1], p[2] + 0.011), 0.0046, 9)
    return g


def front(coll, x, y, z, code):
    p = (x + 5.831, y, z)
    place("board", writing_board, code + "  /  Chalkboard and tray", coll, p)
    place("clock", clock, code + "  /  Classroom clock", coll, p)
    if code in ("1A", "1C", "3B", "3D"):
        place("lesson", lambda: lecture(0), code + "  /  Lesson in progress", coll, p)
    elif code in ("2A", "1D", "3C", "3A"):
        place("practice", lambda: lecture(1), code + "  /  After-school schedule", coll, p)
    podium = place("teacher", teacher_desk, code + "  /  Teacher desk", coll, (x + 4.375, y, z))
    place("attendance", register, code + "  /  Attendance book", coll, (0, 0, 0.91865), parent=podium)
