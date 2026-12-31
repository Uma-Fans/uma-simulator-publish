"""Tracen Academy. Full-depth fenestration, structural bays, belfry and roofscape."""

from math import cos, pi, sin, sqrt

from craft import (
    Mesh,
    brick,
    bronze,
    bulb,
    clear,
    collection,
    glass,
    gold,
    instance,
    iron,
    ivory,
    lamp,
    lime,
    mat,
    navy,
    oak,
    roof,
    sage,
    seam,
    shade,
    sill,
    teak,
    trim,
)

school = collection("03   /   Central academy")
order = collection("01   /   Teaching wings", school)
front = collection("02   /   Portico and lantern tower", school)
roofs = collection("03   /   Copper roofs and plant", school)
step = 4.55
floor = 0.12
bay = 6.0
faces = {}


def weather_sill(g, x, y, z, width):
    """Slope the stone outwards and cut a drip groove behind the nose."""
    # Local Y increases into the room. The level return remains under
    # the glazing, with the runoff clear of the granite course below.
    section = [
        (-0.285, -0.082), (-0.27, -0.102), (-0.248, -0.102),
        (-0.239, -0.09), (-0.23, -0.102), (0.095, -0.102),
        (0.095, 0.002), (-0.118, 0.002), (-0.27, -0.014), (-0.285, -0.03),
    ]
    n = len(section)
    points = [(x + side * (width / 2 + 0.125), y + dy, z + dz) for side in (-1, 1) for dy, dz in section]
    sides = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    g.add(ivory, points, sides + [tuple(reversed(range(n))), tuple(range(n, 2 * n))])


def sash(g, x, y, z, width, rise, cap, panes, rows, gl=glass, frame=trim, *, weathering=False):
    """Opening from sill to spring line plus a separately glazed arch."""
    r = width / 2
    top = z + rise
    g.box(gl, x, y, z + rise / 2, width, 0.018, rise)
    for i in range(panes + 1):
        w = 0.065 if i in (0, panes) else 0.034
        g.box(frame, x - r + i * width / panes, y, top - rise / 2, w, 0.095, rise)
    for j in range(rows + 1):
        g.box(frame, x, y, z + rise * j / rows, width, 0.1, 0.07 if j == 0 or j == rows else 0.038)
    for s in [-1, 1]:
        g.box(ivory, x + s * (r + 0.054), y - 0.046, z + rise / 2, 0.106, 0.26, rise)
    if cap:
        g.polygon(
            gl, [(x + r * cos(i * pi / 24), top + cap * sin(i * pi / 24)) for i in range(25)], y, 0.017
        )
        g.arch(frame, x, y, top, r - 0.025, cap - 0.025, 0.052, 0.13)
        g.arch(ivory, x, y - 0.069, top, r + 0.025, cap + 0.025, 0.099, 0.29)
        for i in range(1, panes):
            dx = -r + i * width / panes
            h = cap * sqrt(1 - (dx / r) ** 2)
            g.box(frame, x + dx, y, top + h / 2, 0.036, 0.091, h)
    if weathering:
        weather_sill(g, x, y, z, width)
        # Keep the bead shy of the sill and spring-line transoms.
        g.box(frame, x, y + 0.052, z + rise / 2, 0.018, 0.014, rise - 0.074)
    else:
        g.box(ivory, x, y - 0.095, z - 0.05, width + 0.34, 0.38, 0.104)
    g.box(shade, x, y - 0.045, z - 0.14, width + 0.22, 0.25, 0.082)


def fanwall(g, x, z, r, cap, upper, wall=brick, y=0.18, d=0.36):
    curve = [(x + r * cos(pi - i * pi / 24), z + cap * sin(i * pi / 24)) for i in range(25)]
    g.polygon(wall, curve + [(x + r, upper), (x - r, upper)], y, d)


def relief(g, x, y, z, w, h, cap):
    # The blind arch and foot are the same stone, so a material junction
    # scan misses the dark rectangles where their front faces coincided.
    foot = 0.095
    for s in [-1, 1]:
        g.box(ivory, x + s * w / 2, y, z + h / 2 + foot / 4, 0.085, 0.1, h - foot / 2)
    g.arch(ivory, x, y, z + h, w / 2 - 0.045, cap, 0.086, 0.1)
    g.box(ivory, x, y - 0.006, z, w + 0.11, 0.112, foot)


def _weather_courses(g, pier=False):
    """Scribe matching falls on the horizontal stone and timber returns.

    Both arms of a corner have the same 1:100 fall towards the façade.
    Their exposed arris follows the 45° bisector, even at the 400 mm
    offset bays. Leave the ground datum and the window fittings in place.
    """
    for face in g.f:
        if len(face) != 4:
            continue
        vertices = [g.v[i] for i in face]
        if not pier and max(abs(x) for x, _, _ in vertices) < 2.999:
            continue
        z = vertices[0][2]
        if z <= 0.03 or any(abs(v[2] - z) > 1e-6 for v in vertices):
            continue
        for i, (x, y, _) in zip(face, vertices):
            g.v[i] = (x, y, z + y * 0.01)


def make_bay(high=0, levels=3, wall=brick, entrance=False, studio=False, windows=None):
    g = Mesh()
    for k in range(levels):
        base = k * step
        if k == 0 and entrance:
            for side in (-1, 1):
                g.box(wall, side * 2.1, 0.179, 2.275, 1.8, 0.358, 4.55)
                g.box(lime, side * 2.1, 0.379, 2.275, 1.8, 0.04, 4.55)
                g.box(shade, side * 2.1, -0.046, 0.2, 1.8, 0.13, 0.4)
                g.box(ivory, side * 1.2, 0.024, 1.362, 0.199, 0.516, 2.724)
                g.box(teak, side * 1.048, 0.583, 1.39, 0.084, 1.124, 2.594)
                g.box(clear, side * 0.988, 0.593, 1.683, 0.035, 0.89, 1.674)
                g.box(gold, side * 0.936, 0.98, 1.378, 0.048, 0.061, 0.503)
            fanwall(g, 0, 2.716, 1.2, 1, 4.55, ivory)
            g.arch(trim, 0, -0.126, 2.716, 1.113, 0.927, 0.163, 0.226)
            g.box(ivory, 0, -0.206, 0.059, 2.64, 1.326, 0.119)
            g.box(shade, 0, -1.29, 0.042, 3.158, 0.868, 0.091)
            g.box(roof, 0, -1.017, 4.12, 5.96, 2.277, 0.174)
            g.box(trim, 0, -1.027, 4.027, 6.01, 2.293, 0.121)
            continue
        r = 0.97 if k == 0 else 0.634
        centers = [0] if k == 0 else [-1.54, 0, 1.54]
        z = base + (0.53 if k == 0 else 1.19)
        arch = 0.92 if k == 0 else 0.63
        rise = 2.39 if k == 0 else 1.91
        if windows:
            centers = windows[0 if k == 0 else 1]
            if k == 0 and len(centers) == 2:
                r, arch = 0.634, 0.63
        if studio:
            r, centers, z, arch, rise = 0.726, [-1.72, 0, 1.72], base + 1.04, 0.442, 2.142
        g.slab(wall, -3, 3, 0, 0.36, base, z)
        # Thin plaster returns on the inside follow the same openings as the masonry.
        g.slab(lime, -3, 3, 0.36, 0.388, base, z)
        g.box(teak, 0, 0.408, z - 0.062, 6, 0.094, 0.122)
        if k and not studio:
            g.box(sage, 0, 0.404, base + 0.533, 6, 0.045, 1.051)
            g.box(teak, 0, 0.423, base + 0.216, 6, 0.091, 0.176)
            for xa in [-2.8, -1.54, 0, 1.54, 2.8]:
                g.box(teak, xa, 0.424, base + 0.614, 0.09, 0.08, 0.865)
        prev = -3
        for x in centers:
            g.slab(wall, prev, x - r, 0, 0.36, z, base + step)
            fanwall(g, x, z + rise, r, arch, base + step, wall)
            g.slab(lime, prev, x - r, 0.36, 0.388, z, base + step)
            fanwall(g, x, z + rise, r, arch, base + step, lime, 0.374, 0.028)
            for s in [-1, 1]:
                g.box(teak, x + s * (r + 0.05), 0.391, z + rise * 0.5, 0.119, 0.129, rise + 0.04)
            g.arch(teak, x, 0.391, z + rise, r - 0.011, arch - 0.011, 0.119, 0.119)

            sash(
                g,
                x,
                0.084,
                z,
                r * 2,
                rise,
                arch,
                2,
                3,
                clear if k == 0 or studio else glass,
                oak if studio else trim,
                weathering=not entrance,  # Keep the entry mesh and door face ranges unchanged.
            )
            prev = x + r
        g.slab(wall, prev, 3, 0, 0.36, z, base + step)
        g.slab(lime, prev, 3, 0.36, 0.388, z, base + step)
        if k == 0:
            for s in (-1, 1) if len(centers) == 1 else ():
                relief(g, s * 1.84, -0.038, 0.61, 0.85, 1.94, 0.39)
            g.box(shade, 0, -0.046, 0.2, 6, 0.13, 0.4)
            g.box(ivory, 0, -0.115, 0.398, 6, 0.14, 0.066)
            if levels > 1:
                g.frustum(roof, 0, -0.412, 4.08, 4.75, 6, 1.05, 6, 0.02)
                g.box(navy, 0, -0.48, 4.04, 6, 0.9, 0.08)
                g.box(seam, 0, -0.95, 4.115, 6, 0.079, 0.11)
                for i in range(-4, 5):
                    x = i * 0.65
                    g.rod(seam, (x, -0.942, 4.13), (x, -0.417, 4.761), 0.012, 6)
        else:
            piers = [(centers[0] + centers[1]) / 2] if windows else [-0.77, 0.77]
            for u in piers:
                g.box(ivory, u, -0.045, base + 0.59, 0.134, 0.14, 1.08)
            g.box(ivory, 0, -0.078, base + 0.16, 6, 0.21, 0.31)
            g.box(ivory, 0, -0.087, z - 0.12, 4.74, 0.23, 0.2)
    h = levels * step
    if high:
        g.box(wall, 0, 0.18, h + high / 2, 6, 0.36, high)
    cap_bay(g, h + high, weather=not (entrance or studio or windows))
    return g


def cap_bay(g, h, *, weather=True):
    """Continue the six-metre cornice and standing seams over a window or open arch."""
    for dz, d, t, m in [
        (0, 0.51, 0.19, ivory),
        (0.18, 0.66, 0.22, ivory),
        (0.35, 0.75, 0.1, shade),
        (0.47, 0.89, 0.16, ivory),
    ]:
        g.box(m, 0, 0.33 - d / 2, h + dz, 6, d, t)
    g.frustum(roof, 0, 0.19, h + 0.55, h + 1.19, 6, 1.51, 6, 0.55)
    g.box(seam, 0, -0.059, h + 1.2, 6, 0.118, 0.065)
    for x in [i * 0.6 + 0.3 for i in range(-5, 5)]:
        g.rod(seam, (x, -0.563, h + 0.552), (x, -0.09, h + 1.19), 0.012, 6)
    if weather:
        _weather_courses(g)


def pilaster(high, levels=3):
    g = Mesh()
    h = step * levels + high
    g.box(ivory, 0, -0.012, h / 2, 0.78, 0.57, h)
    g.box(shade, 0, -0.041, 0.21, 1.02, 0.74, 0.42)
    g.box(ivory, 0, -0.12, 0.51, 0.92, 0.67, 0.19)
    for a in range(levels):
        for z, w, d, t in [
            (0.04, 0.96, 0.77, 0.16),
            (0.26, 0.86, 0.7, 0.094),
            (step - 0.18, 0.9, 0.71, 0.128),
        ]:
            g.box(ivory, 0, -0.068, a * step + z, w, d, t)
    g.box(trim, 0, -0.31, h * 0.51, 0.54, 0.084, h - 0.98)
    for dz, w, d, t, m in [
        (-0.22, 0.92, 0.84, 0.17, ivory),
        (-0.08, 1.06, 0.93, 0.14, ivory),
        (0.15, 1.17, 1, 0.23, ivory),
        (0.36, 1.24, 1.1, 0.095, shade),
        (0.485, 1.37, 1.24, 0.16, trim),
    ]:
        g.box(m, 0, -0.11, h + dz, w, d, t)
    return g


def facade(coll, start, rot, n, high=0, levels=3, wall=brick, end=True, entrances=(), studios=(), windows=None):
    for i in range(n + 1):
        if i == n and not end:
            break
        for what in ["Pier", "Bay"] if i < n else ["Pier"]:
            loc = (
                start[0] + (i * 6 + (3 if what == "Bay" else 0)) * cos(rot),
                start[1] + (i * 6 + (3 if what == "Bay" else 0)) * sin(rot),
                0,
            )
            entry = what == "Bay" and i in entrances
            studio = what == "Bay" and i in studios
            layout = windows.get(i) if windows and what == "Bay" else None
            key = (what, high, levels, wall, entry, studio, layout)
            name = what + "   /   " + str(levels) + " floors"
            if key not in faces:
                g = make_bay(high, levels, wall, entry, studio, layout) if what == "Bay" else pilaster(high, levels)
                if what == "Pier":
                    _weather_courses(g, pier=True)
                faces[key] = g.finish(name, coll, loc, rot, bevel=0.012)
                if what == "Bay" and not entry:
                    # A single chamfer keeps the 12 mm highlight and the 24
                    # radial divisions. Operable doors retain both segments.
                    faces[key].modifiers["Edge highlights"].segments = 1
                    faces[key].data["closed_bay"] = True
            else:
                instance(faces[key], name, loc, rot, coll)


def rooftop(coll, x, y, w, d, h, plant=True):
    a = Mesh()
    a.box(sill, 0, 0, h - 0.145, w, d, 0.29)
    for s in (-1, 1):
        a.box(shade, s * (w / 2 - 0.17), 0, h + 0.38, 0.22, d - 0.36, 0.78)
        a.box(seam, s * (w / 2 - 0.17), 0, h + 0.805, 0.32, d - 0.1, 0.085)
        a.box(shade, 0, s * (d / 2 - 0.17), h + 0.38, w - 0.36, 0.22, 0.78)
        a.box(seam, 0, s * (d / 2 - 0.17), h + 0.805, w - 0.1, 0.32, 0.085)
    for i in range(1, int(w / 2) + 1):
        a.box(shade, -w / 2 + 2 * i - 0.24, 0, h + 0.009, 0.028, d - 0.5, 0.016)
    for i in range(1, int(d / 2) + 1):
        a.box(shade, 0, -d / 2 + 2 * i - 0.24, h + 0.009, w - 0.5, 0.03, 0.016)
    if plant:
        for u in [-1, 1]:
            for i in range(2):
                X = u * (w * 0.29 - 2.4 * i)
                Y = d * 0.21
                a.box(shade, X, Y, h + 0.21, 2.05, 2.1, 0.4)
                a.box(navy, X, Y, h + 0.6, 1.87, 1.91, 0.5)
                for l in range(6):
                    a.box(seam, X, Y, h + 0.41 + l * 0.079, 1.99, 2.05, 0.025)
                a.frustum(ivory, X, Y, h + 0.88, h + 1.15, 2.16, 2.23, 1.66, 1.72)
    a.finish("Flat roof   /   expansion joints and louvred cowls", coll, (x, y, 0), bevel=0.019)


def portico():
    g = Mesh()
    # deep three-arch loggia with rusticated side supports
    for x, r in [(-4.2, 1.28), (0, 2.37), (4.2, 1.28)]:
        h = 0.67 if x else 0.96
        fanwall(g, x, 3.28, r, h, 4.92, ivory, 0, 0.82)
        g.arch(shade, x, -0.389, 3.28, r - 0.01, h - 0.01, 0.14, 0.132)
        g.arch(trim, x, -0.454, 3.28, r + 0.066, h + 0.066, 0.106, 0.085)
        g.box(ivory, x, -0.47, 3.28 + h + 0.09, 0.26, 0.215, 0.34)
    for x, w in [(-5.94, 0.92), (-2.645, 0.55), (2.645, 0.55), (5.94, 0.92)]:
        g.box(ivory, x, 0, 2.45, w, 0.88, 4.92)
        for i in range(7):
            g.box(ivory, x, -0.151, 0.31 + i * 0.438, w + 0.108, 1.088, 0.406)
        for z, m, t, wd in [
            (0.235, shade, 0.47, 0.23),
            (0.54, ivory, 0.132, 0.185),
            (3.18, ivory, 0.137, 0.22),
            (3.32, trim, 0.1, 0.25),
        ]:
            g.box(m, x, -0.066, z, w + wd, 1.38, t)
    for z, d, h, m in [
        (4.74, 1.59, 0.17, ivory),
        (4.91, 1.75, 0.17, trim),
        (5.105, 1.81, 0.22, navy),
        (5.3, 1.99, 0.23, ivory),
        (5.46, 2.01, 0.077, seam),
    ]:
        g.box(m, 0, 0, z, 13.24, d, h)
    for i in range(-16, 17):
        g.box(ivory, i * 0.38, -0.891, 5.084, 0.228, 0.174, 0.17)
    g.box(ivory, 0, 1.82, 4.72, 12.82, 3.6, 0.42)
    for s in (-1, 1):
        g.box(shade, s * 6.21, 1.17, 2.4, 0.4, 2.55, 4.8)
        for offset in [-0.48, 0, 0.48]:
            g.box(ivory, s * 6.143 + offset * 0.7, 2.28, 9.8, 0.28, 4.04, 9.7)
        # Warm brick spandrels and monumental pilasters
        g.slab(brick, s * 2.27, s * 6.4, 0, 0.42, 4.9, 14.75)
        for z, h in [(5.76, 0.89), (9.2, 0.61), (13.95, 0.9)]:
            g.box(ivory, s * 4.21, -0.075, z, 4.17, 0.24, h)
        for x in (3.16, 5.22):
            g.box(ivory, s * x, -0.264, 9.99, 0.83, 0.63, 9.08)
            g.box(trim, s * x, -0.59, 9.96, 0.492, 0.088, 8.89)
            for z, w, d, h in [
                (5.72, 1.08, 0.99, 0.37),
                (9.19, 1.046, 0.94, 0.42),
                (9.45, 1.188, 1, 0.1),
                (13.99, 1.02, 0.81, 0.46),
                (14.28, 1.18, 0.94, 0.16),
            ]:
                g.box(ivory, s * x, -0.236, z, w, d, h)
    for z1, z2 in [(4.91, 6.12), (8.65, 10.16)]:
        g.slab(brick, -2.27, 2.27, 0, 0.42, z1, z2)
        for x in (-2.25, -0.74, 0.74, 2.25):
            g.box(ivory, x, -0.031, (z1 + z2) / 2, 0.158, 0.21, z2 - z1)
    sash(g, 0, 0.094, 6.12, 4.54, 2.53, 0, 7, 4)
    sash(g, 0, 0.094, 10.16, 4.54, 2.41, 1.08, 7, 4)
    fanwall(g, 0, 12.57, 2.27, 1.08, 14.75, brick)
    for x in [-0.971, 0.971]:
        g.box(ivory, x, -0.051, 7.41, 0.155, 0.245, 2.64)
        g.box(ivory, x, -0.051, 11.79, 0.155, 0.245, 3.23)
    for z, w, d, h, m in [
        (14.53, 13.22, 1, 0.38, ivory),
        (14.83, 13.62, 1.31, 0.23, trim),
        (15.07, 14.01, 1.65, 0.28, ivory),
    ]:
        g.box(m, 0, 0, z, w, d, h)
    for i in range(-7, 8):
        g.arch(ivory, i * 0.794, -0.29, 14.04, 0.34, 0.246, 0.095, 0.3, 12)
    g.frustum(roof, 0, 1.39, 15.2, 16.23, 14.11, 4.51, 13.04, 3.03)
    g.box(seam, 0, -0.141, 16.23, 13.2, 0.12, 0.08)
    g.finish("Grand entrance   /   orders, arcade and tall transoms", front, (0, 112, 0), bevel=0.016)
    # Glazed recessed vestibule with double doors opened into the hall.
    g = Mesh()
    for x in [-4.16, 4.16]:
        sash(g, x, 0.03, 0.18, 3.72, 3.86, 0.44, 5, 5, clear, teak)
    for x in [-6.18, -2.17, 2.17, 6.18]:
        g.box(teak, x, 0, 2.42, 0.345, 0.31, 4.71)
    g.box(teak, 0, 0, 3.19, 4.22, 0.31, 0.175)
    sash(g, 0, 0, 3.31, 4.06, 1.17, 0, 6, 2, clear, teak)
    for s in (-1, 1):
        sash(g, s * 1.705, 0, 0.13, 0.59, 2.98, 0, 1, 4, clear, teak)
        g.box(teak, 1.349 * s, 0, 1.65, 0.146, 0.295, 3.19)
    g.finish("Vestibule   /   borrowed light", front, (0, 114.72, 0), bevel=0.011)
    for s in (-1, 1):
        g = Mesh()
        g.box(teak, 0, 0, 1.56, 1.24, 0.12, 2.96)
        for z in (0.5, 1.04, 2.04):
            h = 0.4 if z < 1.5 else 1.35
            g.box(oak, 0, 0, z, 1.04, 0.137, h)
            g.box(teak, 0, 0, z, 0.95, 0.15, h - 0.088)
        g.rod(gold, (-0.48 * s, -0.144, 1.03), (-0.48 * s, -0.144, 1.61), 0.029)
        g.box(gold, -0.48 * s, -0.11, 1.32, 0.077, 0.08, 0.46)
        g.finish(
            "Panel door   /   open leaf", front, (s * 1.23, 115.34, 0.073), -s * pi * 0.465, bevel=0.015
        )


def insignia(g, y, z, s):
    # Gilded horseshoe, hobnails and a pair of laurel sprays
    g.arch(trim, 0, y, z, 0.46 * s, 0.52 * s, 0.129 * s, 0.112 * s, 36, pi, 2 * pi)
    for side in (-1, 1):
        g.box(trim, side * 0.525 * s, y, z + 0.2 * s, 0.13 * s, 0.119 * s, 0.43 * s)
        g.box(gold, side * 0.528 * s, y, z + 0.396 * s, 0.188 * s, 0.165 * s, 0.122 * s)
        for k in range(6):
            a = k * 0.326
            g.ell(
                gold,
                side * s * 0.527 * cos(a),
                y - 0.067 * s,
                z - s * 0.584 * sin(a),
                s * 0.044,
                0.036,
                s * 0.044,
                8,
            )
        for i in range(9):
            a = i * 0.198
            u = s * side * 0.775 * sin(a)
            v = z - s * 0.856 * cos(a)
            g.rod(
                gold,
                (u, y, v),
                (s * side * 0.775 * sin(a + 0.25), y, z - s * 0.856 * cos(a + 0.25)),
                0.019 * s,
            )
            g.rod(
                trim,
                (u, y, v),
                (u + s * side * 0.23 * sin(a + 0.69), y, v - s * 0.242 * cos(a + 0.69)),
                0.065 * s,
                8,
                0.005,
            )
            g.rod(
                trim,
                (u, y, v),
                (u + s * side * 0.175 * cos(a + 0.94), y, v + s * 0.193 * sin(a + 0.94)),
                0.048 * s,
                8,
                0.005,
            )
    g.ell(gold, 0, y, z - 0.856 * s, 0.11 * s, 0.08 * s, 0.12 * s)


def tower():
    # Separate rotated faces keep masonry periods and light wells identical on all sides.
    g = Mesh()
    for z, w, h, m in [
        (15.49, 10.55, 0.97, ivory),
        (16.04, 10.96, 0.15, shade),
        (16.24, 11.15, 0.25, trim),
        (20.37, 9.96, 0.42, ivory),
        (20.63, 10.23, 0.15, shade),
        (20.81, 10.64, 0.2, trim),
        (23.97, 6.42, 0.27, ivory),
        (24.16, 6.73, 0.16, trim),
        (27.38, 6.63, 0.17, ivory),
        (27.57, 6.84, 0.26, navy),
        (27.76, 7, 0.14, seam),
    ]:
        g.box(m, 0, 0, z, w, w, h)
    g.frustum(roof, 0, 0, 20.91, 23.87, 10.62, 10.62, 6.33, 6.33)
    g.frustum(roof, 0, 0, 27.79, 33.66, 7.06, 7.06, 0.28, 0.28)
    for i in (-1, 1):
        for j in (-1, 1):
            g.rod(seam, (i * 5.28, j * 5.28, 20.93), (i * 3.134, j * 3.134, 23.93), 0.055)
            g.rod(seam, (i * 3.54, j * 3.54, 27.8), (i * 0.137, j * 0.137, 33.69), 0.043)
            g.turn(gold, i * 5.04, j * 5.04, [(20.86, 0.139), (21.06, 0.13), (21.19, 0.19), (21.66, 0.037)])
    g.turn(gold, 0, 0, [(33.54, 0.22), (33.79, 0.18), (33.88, 0.25), (34.04, 0.145), (34.29, 0.118)])
    g.arch(gold, 0, 0, 34.92, 0.594, 0.63, 0.197, 0.24, 40, pi, 2 * pi)
    for s in [-1, 1]:
        g.box(gold, s * 0.692, 0, 35.145, 0.201, 0.24, 0.46)
        g.box(gold, s * 0.692, 0, 35.397, 0.335, 0.28, 0.166)
    # A real suspended bell, wheel and clapper visible through the open arches.
    g.turn(
        bronze,
        0,
        0,
        [
            (24.86, 1.11),
            (24.94, 1.17),
            (25.05, 1.11),
            (25.21, 0.953),
            (25.5, 0.80),
            (25.96, 0.669),
            (26.25, 0.602),
            (26.36, 0.52),
            (26.47, 0.21),
        ],
        64,
    )
    for z, r in [(24.91, 1.178), (25.1, 1.078), (26.14, 0.655), (26.217, 0.63)]:
        g.turn(gold, 0, 0, [(z, r), (z + 0.039, r)], 64)
    g.box(teak, 0, 0, 26.74, 5.05, 0.46, 0.35)
    g.turn(iron, 0, 0, [(24.57, 0.088), (26.7, 0.088)])
    g.ell(bronze, 0, 0, 24.61, 0.172, 0.172, 0.18)
    g.finish("Crown   /   pitched zinc, bell, clapper and horseshoe", front, (0, 119, 0), bevel=0.018)
    g = Mesh()
    for s in (-1, 1):
        g.box(brick, s * 3.989, -4.58, 18.32, 1.47, 0.39, 3.98)
        g.box(ivory, s * 4.47, -4.46, 18.29, 0.565, 0.824, 4.123)
        g.box(ivory, s * 3.011, -4.61, 18.29, 0.46, 0.533, 4.123)
        g.box(ivory, s * 2.45, -2.45, 25.76, 1, 1, 3.13)
        for z, w, h in [
            (24.44, 1.33, 0.26),
            (24.68, 1.144, 0.17),
            (26.97, 1.13, 0.169),
            (27.19, 1.37, 0.26),
        ]:
            g.box(ivory, s * 2.45, -2.45, z, w, w, h)
    for x in (-2, 0, 2):
        g.box(brick, x, -4.58, 16.591, 2, 0.39, 0.53)
        for s in (-1, 1):
            g.box(brick, x + s * 0.87, -4.58, 18.637, 0.26, 0.39, 3.53)
        sash(g, x, -4.712, 16.85, 1.48, 2.255, 0.78, 2, 4)
        fanwall(g, x, 19.105, 0.74, 0.78, 20.39, brick, -4.58, 0.39)
    fanwall(g, 0, 25.79, 1.965, 1.286, 27.39, ivory, -2.466, 0.768)
    g.arch(trim, 0, -2.889, 25.79, 1.941, 1.26, 0.131, 0.21)
    for i in range(-6, 7):
        g.rod(seam, (i * 0.79, -5.322, 20.93), (i * 0.47, -3.163, 23.867), 0.015, 6)
        g.rod(seam, (i * 0.527, -3.547, 27.806), (i * 0.021, -0.14, 33.675), 0.012, 6)
    a = g.finish("Crown   /   south belfry arcade", front, (0, 119, 0), bevel=0.015)
    for k in range(1, 4):
        instance(a, "Crown   /   return arcade", (0, 119, 0), k * pi / 2)
    g = Mesh()
    insignia(g, -4.52, 22.51, 1.41)
    # follow mansard slope around emblem center
    g.v = [(x, y + (z - 22.51) * 0.711, z) for x, y, z in g.v]
    g.finish("Enamel crest   /   hand-set laurel leaves", front, (0, 119, 0), bevel=0.009)
    g = Mesh()
    insignia(g, -1.052, 5.13, 0.73)
    g.finish("Portico   /   brass seal", front, (0, 112, 0), bevel=0.004)


def body():
    for s in [-1, 1]:
        x = 6.4 if s == 1 else -18.4
        facade(order, (x, 114), 0, 2, 0.8)
        facade(order, (18.4 if s == 1 else -36.4, 116), 0, 3)
        facade(order, (s * 36.4, 116 if s == 1 else 134), s * pi / 2, 3, entrances=(0,) if s > 0 else (2,))
        facade(order, (36.4 if s == 1 else -6.4, 134), pi, 5, studios=range(1, 5) if s > 0 else range(4))
        rooftop(roofs, 12.4 * s, 124, 12, 20, 14.54, False)
        rooftop(roofs, 27.4 * s, 125, 18, 18, 13.82)
        a = Mesh()
        for x0, y0, d, h in [(6.24, 113, 2.04, 14.8), (18.31, 115, 2.04, 14.45)]:
            a.box(brick, x0 * s, y0, h / 2, 0.37, d, h)
            for z in [0.32, 4.45, 9.21, 13.76]:
                a.box(ivory, s * x0, y0, z, 0.54, d, 0.29)
            a.box(roof, s * x0, y0, h + 0.33, 0.55, d, 0.73)
        for x in [18.37, 35.99]:
            a.box(ivory, s * x, 125, 14.12, 0.49, 17.93, 0.63)
            a.box(roof, s * x, 125, 14.53, 0.46, 17.93, 0.38)
        a.box(roof, s * 12.4, 133.83, 14.66, 12, 0.47, 1.16)
        a.box(roof, s * 18.26, 124, 14.91, 0.47, 19.96, 0.89)
        a.finish("Masonry returns and stepped parapets", order, bevel=0.018)
    rooftop(roofs, 0, 123.48, 12.8, 20.99, 14.95, False)
    # Central library extends behind the teaching wings.
    facade(order, (6.4, 134), pi / 2, 4)
    facade(order, (-6.4, 158), -pi / 2, 4)
    facade(order, (6, 158), pi, 2)
    rooftop(roofs, 0, 146, 12.8, 24, 13.79, False)
    g = Mesh()
    for s in [-1, 1]:
        g.box(ivory, s * 6.2, 157.78, 6.9, 0.54, 0.48, 13.8)
        g.box(ivory, s * 6.195, 123.5, 14.349, 0.35, 20.93, 1.26)
    g.box(roof, 0, 133.88, 14.8, 12.77, 0.5, 1.22)
    g.finish("Coping   /   central returns", roofs)


portico()
tower()
body()


def roof_access():
    """Roof over the east wing, with a ladder, arched stairwell and weathering details."""
    oxide = mat(
        "Roof pavilion • oxblood brick",
        "864b3d",
        grain=9,
        other="af6b54",
        bump=0.014,
        coursing=(0.259, 0.102, "c5b9a4", 0.003, 0.5),
    )
    pewter = mat("Maintenance ladder • bright tin", "b5c5ca", 0.21, 0.81)
    g = Mesh()
    g.box(oxide, 0, 0, 1.612, 4.386, 4.179, 3.224)
    for z, w, t, m in [
        (0.14, 4.881, 0.28, shade),
        (0.311, 4.523, 0.092, ivory),
        (3.128, 4.622, 0.183, shade),
        (3.278, 4.924, 0.181, ivory),
    ]:
        g.box(m, 0, 0, z, w, w - 0.207, t)
    g.box(navy, 0.429, -2.137, 1.586, 1.266, 0.114, 1.339)
    g.polygon(
        glass,
        [(0.429 + 0.634 * cos(i * pi / 24), 2.251 + 0.61 * sin(i * pi / 24)) for i in range(25)],
        -2.206,
        0.075,
    )
    g.box(glass, 0.429, -2.211, 1.586, 1.242, 0.071, 1.336)
    g.arch(teak, 0.429, -2.268, 2.251, 0.607, 0.595, 0.084, 0.126)
    for i in range(15):
        g.arch(
            red_roof,
            0.429,
            -2.165,
            2.251,
            0.701,
            0.689,
            0.162,
            0.162,
            5,
            i * pi / 15 + 0.006,
            (i + 1) * pi / 15 - 0.006,
        )
    for s in (-1, 1):
        g.box(teak, 0.429 + s * 0.641, -2.261, 1.6, 0.09, 0.133, 1.36)
    g.box(teak, 0.429, -2.254, 2.239, 1.343, 0.147, 0.119)
    g.box(teak, 0.429, -2.254, 1.61, 0.094, 0.149, 1.346)
    g.box(ivory, 0.429, -2.186, 0.902, 1.674, 0.293, 0.124)
    for y in [-1.53, -0.891]:
        g.rod(pewter, (2.568, y, 0.067), (2.568, y, 3.818), 0.042)
        for k in range(16):
            p = pi * k / 16
            q = pi * (k + 1) / 16
            g.rod(
                pewter,
                (2.127 + 0.441 * cos(p), y, 3.818 + 0.441 * sin(p)),
                (2.127 + 0.441 * cos(q), y, 3.818 + 0.441 * sin(q)),
                0.042,
            )
        g.rod(pewter, (1.686, y, 3.818), (1.686, y, 3.354), 0.042)
        for z in [0.43, 1.29, 2.23, 2.88]:
            g.rod(pewter, (2.17, y, z), (2.57, y, z), 0.027)
    for j in range(12):
        z = 0.245 + 0.294 * j
        g.rod(pewter, (2.568, -1.53, z), (2.568, -0.891, z), 0.028)
    g.box(iron, 1.837, -2.184, 2.628, 0.3, 0.119, 0.496)
    g.box(bulb, 1.837, -2.267, 2.628, 0.266, 0.092, 0.35)
    g.finish(
        "Roof stairwell   /   access ladder and granite flashing",
        roofs,
        (22.777, 125.04, 13.84),
        bevel=0.01,
    )
    g = Mesh()
    for x in [30.11, 34.93]:
        g.turn(sill, x, 121.581, [(13.82, 0.493), (14.028, 0.493), (14.028, 0.275), (14.563, 0.275)], 24)
        g.turn(iron, x, 121.581, [(14.54, 0.246), (14.835, 0.246)], 24)
        g.turn(pewter, x, 121.581, [(14.819, 0.398), (14.91, 0.398), (15.017, 0.123)], 24)
    g.finish("Roof   /   pair of vent cowls", roofs)


red_roof = mat("Roof • voussoirs", "ae6e51", 0.67)
roof_access()
for s in [-1, 1]:
    lamp("Tower   /   lantern glow", front, (s * 2.21, 116.27, 18.26), 0, 242, (1, 0.751, 0.39), 0.75)
    lamp("Tower   /   belfry light", front, (s * 1.34, 117.4, 24.66), 0, 74, (1, 0.628, 0.326), 0.32)
