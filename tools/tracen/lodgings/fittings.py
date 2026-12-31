"""Soft furnishings, lamps, planters and repeated furniture parts."""

from math import cos, pi, sin, sqrt, tau

from craft import Mesh, oak, sill, teak, trim
from joinery import arc_rect
from lodgings.site import (
    ash,
    bronzed,
    cedar,
    celery,
    citrus,
    corn,
    flax,
    forest,
    ink,
    jade,
    join,
    leaf,
    nightlight,
    ochre,
    petal,
    place_many,
    prints,
    rice,
    steel,
)


def patch(mesh, material, rows):
    n = len(rows[0])
    faces = [
        (j * n + i, j * n + i + 1, j * n + i + n + 1, j * n + i + n)
        for j in range(len(rows) - 1)
        for i in range(n - 1)
    ]
    mesh.add(material, [p for row in rows for p in row], faces, smooth=True)


def board(m, material, x, y, z, w, d, h, r, edge=0, steps=4):
    """Loft rounded edges separately from the flat, load-bearing centre."""
    levels = [(-h / 2, 0), (h / 2, 0)]
    if edge:
        levels = [
            (-h / 2, edge), (-h / 2 + edge, 0),
            (h / 2 - edge, 0), (h / 2, edge),
        ]
    rings = [
        [(x + u, y + v, z + dz) for u, v in arc_rect(w - 2 * inset, d - 2 * inset, r - inset, steps)]
        for dz, inset in levels
    ]
    m.skin(material, rings, caps=False)
    # Two chords isolate the rounded end grain. Only the uninterrupted
    # rectangle between them needs to participate in triangle collision.
    n = steps + 1
    for ring, bottom in ((rings[0], True), (rings[-1], False)):
        if w > d:
            ends = [tuple(range(n, 3 * n)), (*range(3 * n, 4 * n), *range(n))]
        else:
            ends = [tuple(range(2 * n)), tuple(range(2 * n, 4 * n))]
        centre = (n - 1, n, 3 * n - 1, 3 * n) if w > d else (0, 2 * n - 1, 2 * n, 4 * n - 1)
        faces = [centre, *ends]
        m.add(material, ring, [f[::-1] for f in faces] if bottom else faces)


def pillow(m, material, x, y, width, profile, steps=12):
    """Closed fabric shell. Each section sets the back and front contact limits."""
    rings = []
    for z, back, front, fullness in profile:
        ring = []
        for i in range(steps):
            a = i * tau / steps
            u, v = cos(a), sin(a)
            dx = 0.5 * width * fullness * sqrt(abs(u)) * (1 if u > 0 else -1)
            # Flatten the contact strip, leaving curved shoulders at both ends.
            dy = 0.5 * (front - back) * min(1, 1.08 * sqrt(abs(v))) * (1 if v > 0 else -1)
            ring.append((x + dx, y + 0.5 * (front + back) + dy, z))
        rings.append(ring)
    m.skin(material, rings)


def cushion(m, material, x, y, z, w, d, h, pitch=0, yaw=0):
    def rounded(t, power=0.43):
        return abs(t) ** power * (1 if t >= 0 else -1)

    rows = []
    for j in range(19):
        a = -pi / 2 + 0.0001 + j * (pi - 0.0002) / 18
        row = []
        for i in range(37):
            t = i * tau / 36
            u = 0.5 * w * rounded(cos(t)) * rounded(cos(a))
            v = 0.5 * d * rounded(sin(t)) * rounded(cos(a))
            b = 0.5 * h * rounded(sin(a)) * (1 + 0.038 * cos(7 * t) * cos(a))
            r = v * cos(pitch) - b * sin(pitch)
            q = v * sin(pitch) + b * cos(pitch)
            row.append((x + u * cos(yaw) - r * sin(yaw), y + u * sin(yaw) + r * cos(yaw), z + q))
        rows.append(row)
    patch(m, material, rows)


def repeat_room(mesh, tag, bevel=0):
    """Look into the bedroom from the gallery and line up the window's fanlight."""
    mesh.v = [(-x, y, z) for x, y, z in mesh.v]
    mesh.f = [f[::-1] for f in mesh.f]
    place_many(mesh, tag, [(-10.4, -0.208, 3.95, 0, 0)], bevel, segments=1 if bevel <= 0.005 else 2)


def tenon(m, material, a, b, radius, sides, end_radius=None):
    """Both ends finish inside their adjoining fittings."""
    rod = Mesh()
    rod.rod(material, a, b, radius, sides, end_radius)
    m.add(material, rod.v, rod.f[:-2], smooth=True)


def puff(m, material, x, y, z, w, d, h, angle=0, lean=0, *, n=16):
    """Six rounded sections on a plump upholstered pad, sized for repeated seating."""
    rows = []
    for b, r in [(-1, 0.63), (-0.87, 0.924), (-0.57, 0.992), (0.48, 1), (0.884, 0.919), (1, 0.557)]:
        row = []
        for i in range(n + 1):
            a = i * tau / n
            u = cos(a)
            v = sin(a)
            xx = 0.5 * w * r * sqrt(abs(u)) * (1 if u >= 0 else -1)
            yy = 0.5 * d * r * sqrt(abs(v)) * (1 if v >= 0 else -1) + lean * b
            row.append(
                (x + xx * cos(angle) - yy * sin(angle), y + xx * sin(angle) + yy * cos(angle), z + h * 0.5 * b)
            )
        rows.append(row)
    patch(m, material, rows)
    m.add(material, rows[0][:-1] + rows[-1][:-1], [tuple(reversed(range(n))), tuple(range(n, 2 * n))], True)


def plant(m, x, y, z, height, count=14):
    r = min(0.205, height * 0.252)
    m.turn(
        jade,
        x,
        y,
        [(z, r * 0.667), (z + 0.169 * height, r * 0.937), (z + 0.184 * height, r), (z + 0.205 * height, r)],
        12,
    )
    m.turn(teak, x, y, [(z + 0.205 * height, r * 0.912), (z + 0.208 * height, r * 0.912)], 12)
    for i in range(count):
        a = i * 2.3996
        t = i / count
        d = height * (0.391 - 0.301 * t)
        vec = cos(a), sin(a)
        w = min(0.083, height * 0.107)
        verts = []
        for k in range(6):
            f = k / 5
            reach = 0.081 * r + f * d
            spread = sin(f * pi) * w + 0.001
            for side in (-1, 0, 1):
                verts.append(
                    (
                        x + reach * vec[0] - spread * side * vec[1],
                        y + reach * vec[1] + spread * side * vec[0],
                        z
                        + height * (0.17 + (0.186 + 0.669 * t) * f + 0.125 * sin(pi * f))
                        - abs(side) * spread * 0.38,
                    )
                )
        m.add(leaf if i % 3 else forest, verts, [(k, k + 1, k + 4, k + 3) for k in range(15) if k % 3 != 2], True)


def pendant(m, x, y):
    m.turn(bronzed, x, y, [(3.182, 0.079), (3.291, 0.079)], 10)
    m.rod(steel, (x, y, 3.226), (x, y, 2.746), 0.011, 7)
    m.turn(steel, x, y, [(2.65, 0.205), (2.669, 0.207), (2.819, 0.051), (2.857, 0.027)], 14)
    m.turn(nightlight, x, y, [(2.634, 0.182), (2.651, 0.195)], 14)


def cup(m, x, y, z, color=rice):
    m.turn(
        color, x, y, [(z, 0.04), (z + 0.013, 0.043), (z + 0.102, 0.05), (z + 0.106, 0.047), (z + 0.021, 0.035)], 12
    )
    m.turn(teak, x, y, [(z + 0.081, 0.042), (z + 0.084, 0.042)], 12)
    m.arch(color, x + 0.044, y, z + 0.048, 0.024, 0.027, 0.008, 0.009, 8, -1.73, 1.73)


def message_board(m, x, y, z, w=1.48):
    m.box(oak, x, y, z, w, 0.082, 0.872)
    m.box(ochre, x, y - 0.051, z, w - 0.069, 0.031, 0.801)
    for i in range(4):
        for j in range(2):
            x0 = x + (i - 1.5) * w * 0.221
            z0 = z + (j - 0.5) * 0.384 + 0.024 * cos(i + j)
            m.box([rice, jade, citrus, petal][(i + 3 * j) % 4], x0, y - 0.069, z0, w * 0.193, 0.007, 0.301)
            m.box(ink, x0, y - 0.075, z0 + 0.073, w * 0.141, 0.006, 0.021)
            for t in range(4):
                # Printed rules lie just above the card. Their backs and
                # edges used to receive the same bevel as the timber frame.
                u, h = x0 - 0.01 * t, z0 - 0.034 * t
                r = (w * 0.151 - 0.021 * t) / 2
                m.add(cedar, [(u + dx, y - 0.073, h + dz) for dx, dz in (
                    (-r, -0.0035), (r, -0.0035), (r, 0.0035), (-r, 0.0035),
                )], [(0, 1, 2, 3)])
            m.rod(prints[(i + j) % 7], (x0, y - 0.07, z0 + 0.129), (x0, y - 0.099, z0 + 0.129), 0.015, 7)


def sofa(m, x, y, angle, fabric):
    b = Mesh()
    b.box(teak, 0, 0, 0.179, 2.363, 0.846, 0.254)
    b.box(ochre, 0, 0, 0.193, 2.381, 0.872, 0.022)
    for j in (-1, 0, 1):
        puff(b, fabric, j * 0.798, 0.289, 0.693, 0.81, 0.271, 0.989, 0, 0.048)
        puff(b, cedar, j * 0.782, -0.072, 0.408, 0.815, 0.634, 0.213)
        puff(b, ochre, j * 0.782, -0.104, 0.479, 0.797, 0.583, 0.073)
    for s in (-1, 1):
        for t in (-1, 1):
            b.frustum(teak, s * 1.071, t * 0.294, 0, 0.161, 0.078, 0.073, 0.093, 0.091)
        puff(b, fabric, s * 1.197, 0.014, 0.495, 0.132, 0.832, 0.522)
        cushion(b, flax, s * 0.643, -0.024, 0.747, 0.488, 0.182, 0.506, -0.25, 0.164 * s)
        for j in (-1, 0, 1):
            b.box(
                citrus,
                s * 0.643 + 0.017 * s,
                -0.118 + 0.028 * j,
                0.748 + 0.117 * j,
                0.434,
                0.011,
                0.048,
                0.164 * s,
            )
    join(m, b, x, y, 0, angle)


def laptop(m, x, y, z):
    m.box(ink, x, y, z + 0.013, 0.437, 0.283, 0.022)
    m.box(steel, x, y, z + 0.024, 0.424, 0.272, 0.004)
    m.box(ink, x, y + 0.135, z + 0.153, 0.443, 0.024, 0.281)
    m.box(corn, x, y + 0.121, z + 0.159, 0.411, 0.006, 0.222)
    m.box(trim, x, y + 0.117, z + 0.151, 0.358, 0.003, 0.172)
    for i in range(12):
        h = 0.069 + 0.033 * sin(i * 2.15)
        m.box(prints[i % 4], x + 0.024 * (i - 5.5), y + 0.112, z + 0.086 + h * 0.5, 0.016, 0.002, h)
        for j in range(4):
            m.box(ink, x + 0.032 * (i - 5.5), y + 0.03 * j, z + 0.028, 0.028, 0.026, 0.005)
    m.box(sill, x, y - 0.066, z + 0.027, 0.113, 0.069, 0.004)


def rug(m, x, y, w, d):
    m.box(rice, x, y, 0.014, w, d, 0.014)
    for s in (-1, 1):
        m.box(celery, x + s * (w * 0.5 - 0.047), y, 0.023, 0.067, d, 0.003)
        m.box(celery, x, y + s * (d * 0.5 - 0.049), 0.023, w - 0.138, 0.061, 0.003)
    for j in range(8):
        m.box((petal, jade, citrus)[j % 3], x, y + d * 0.092 * (j - 3.5), 0.023, w - 0.332, 0.042, 0.004)


def spindle_chair(m, x, y, angle):
    b = Mesh()
    b.box(oak, 0, 0, 0.442, 0.465, 0.461, 0.053)
    puff(b, celery, 0, 0, 0.48, 0.448, 0.435, 0.055)
    for s in (-1, 1):
        for t in (-1, 1):
            b.turn(ink, 0.213 * s, 0.212 * t, [(0, 0.024), (0.024, 0.023)], 8)
            b.rod(cedar, (0.213 * s, t * 0.212, 0.016), (0.184 * s, t * 0.184, 0.432), 0.024, 8)
        b.rod(oak, (0.192 * s, 0.197, 0.419), (0.197 * s, 0.259, 0.925), 0.019, 8)
    b.box(ash, 0, 0.247, 0.846, 0.447, 0.059, 0.147)
    b.box(cedar, 0, 0.228, 0.639, 0.393, 0.034, 0.041)
    join(m, b, x, y, 0, angle)
