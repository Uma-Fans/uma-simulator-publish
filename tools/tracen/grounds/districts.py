"""Garden lodges, dining rooms, teaching returns, paths and planting."""

from math import cos, pi, sin, tau
from random import Random

import bpy
from craft import (
    Mesh,
    brick,
    clear,
    collection,
    gold,
    instance,
    iron,
    ivory,
    lamp,
    lime,
    mat,
    oak,
    paving,
    roof,
    sage,
    seam,
    shade,
    sill,
    teak,
    tile,
    trim,
)
from grounds.court import kerb
from teaching.rooms import (
    blonde,
    lit,
    parquet,
    text,
    woven_floor,
)
from teaching.school import cap_bay, facade, fanwall, floor, rooftop, sash, step

garden = globals()["sources"]["garden"]
tree = garden["tree"]
rng = Random(4625)
wings = collection("05   /   Academy returns and cloisters")
pavilion = collection("06   /   Dining room and garden lodges")
stump = collection("07   /   Stump garden")
grounds = collection("08   /   Campus walks, boundary and woodlands")
streets = collection("Street and entrance plaza", grounds)
planting = collection("Campus   /   garden belts", grounds)
ways = collection("Connections and signs", grounds)
hibiscus = mat("Bloom • azalea", "ef99ac")
daisy = mat("Bloom • summer daisy", "fffbd7")
asphalt = mat("Road • aggregate", "575d61", grain=33, other="898685", bump=0.009, floor=True)
red = mat(
    "Wall • English red",
    "a64828",
    other="c86941",
    grain=9,
    bump=0.01,
    coursing=(0.29, 0.127, "e4b18a", 0.004, 0.5),
)
shrub = mat("Bed • loam", "503328", grain=14, other="96754c", bump=0.018, floor=True)
green = mat("Bed • salvia", "689733", grain=3, other="4a7730")
sign = mat("Signs • evergreen", "124943", 0.26)


def ranges():
    # Two returns, a narrower office range and rear courtyard.
    # Ground and upper arch centres in each six-metre bay. Put a masonry
    # pier at the end of a partition instead of running plaster into glass.
    split = ((-1.7, 1.7), (-1.7, 1.7))
    upper_pair = ((0,), (-0.77, 0.77))
    for side in (-1, 1):
        x = side * 51
        y = 123
        front = 0 if side < 0 else 1
        facade(wings, (x - 6, 96), 0, 2, windows={front: split})
        # The inner wall faces the courtyard. The stair abuts the wash
        # suite at Y 112.27, so its upper arches shift towards the basins.
        inner = {
            1: upper_pair,
            2 if side < 0 else 6: ((0,), (-0.77 + side * 0.48, 0.77 + side * 0.48)),
            5 if side < 0 else 3: split,
            7: upper_pair,
        }
        facade(
            wings, (x + 6, 96), pi / 2, 9, entrances=(0, 7) if side > 0 else (4,),
            windows=inner if side < 0 else None,
        )
        facade(
            wings, (x - 6, 150), -pi / 2, 9, entrances=(1, 8) if side < 0 else (4,),
            windows=inner if side > 0 else None,
        )
        facade(wings, (x + 6, 150), pi, 2, windows={1 - front: split})
        rooftop(wings, x, y, 12, 54, 13.74)
        shell = Mesh()
        for k in range(3):
            z = floor + k * step
            for finish, za, zb, cut in [
                (parquet[3], z - 0.152, z, k != 0),
                (lime, z + 4.134, z + 4.294, k != 2),
            ]:

                def deck(x1, x2, y1, y2, finish=finish, za=za, zb=zb, side=side, shell=shell):
                    shell.slab(finish, side * x1, side * x2, y1, y2, za, zb)

                if cut:
                    deck(45.28, 56.72, 96.34, 112.29)
                    deck(45.28, 56.72, 116.219, 149.66)
                    deck(45.28, 47.281, 112.29, 116.219)
                    deck(53.356, 56.72, 112.29, 116.219)
                else:
                    deck(45.28, 56.72, 96.34, 149.66)
            for j in range(5):
                door_y = 104.63 + j * 10.66
                X = x + 2.422 * side
                lo, hi = (112.34, 116.20) if j == 1 else (door_y - 0.75, door_y + 0.75)
                if j == 1:
                    shell.slab(lime, X - 0.075, X + 0.075, 107.086, 109.22, z, z + 4.232)
                    shell.slab(lime, X - 0.075, X + 0.075, 109.22, 110.78, z + 2.675, z + 4.232)
                    lo2 = 110.78
                else:
                    lo2 = 96.37 if j == 0 else 96.426 + j * 10.66
                shell.slab(lime, X - 0.075, X + 0.075, lo2, lo, z, z + 4.232)
                shell.slab(lime, X - 0.075, X + 0.075, lo, hi, z + 2.71, z + 4.232)
                shell.slab(lime, X - 0.075, X + 0.075, hi, 107.087 + j * 10.66, z, z + 4.232)
                for Y in (lo, hi):
                    shell.box(teak, X, Y, z + 1.395, 0.23, 0.109, 2.79)
                shell.box(teak, X, (lo + hi) / 2, z + 2.716, 0.232, hi - lo + 0.12, 0.11)
            if k < 2:
                for flight in [0, 1]:
                    yy = 115.245 if not flight else 113.269
                    for i in range(13):
                        xx = 53.356 - ((12 - i if flight else i) + 0.5) * 0.34
                        top = z + (flight * 13 + i + 1) * 0.175
                        shell.box(oak, xx * side, yy, top - 0.133, 0.347, 1.928, 0.254)
                        shell.box(parquet[1], xx * side, yy, top - 0.016, 0.372, 1.938, 0.032)
                        for edge in [-0.883, 0.883]:
                            shell.box(teak, xx * side, yy + edge, top + 0.457, 0.043, 0.052, 0.953)
                    for edge in [-0.883, 0.883]:
                        shell.rod(
                            oak,
                            (side * 53.356, yy + edge, z + 1.013 + flight * step),
                            (side * 48.936, yy + edge, z + 3.288),
                            0.057,
                        )
                shell.box(oak, side * 48.105, 114.247, z + 2.175, 1.686, 3.979, 0.2)
                shell.box(lime, side * 47.26, 114.247, z + 2.289, 0.099, 4.02, 4.6)
            # Close the wash suite all the way to the courtyard façade.
            # The other side stays open to the passage lounge.
            for edge, end in ((112.27, 45.36), (116.234, 47.2335)):
                shell.slab(lime, side * end, side * 53.3765, edge - 0.0335, edge + 0.0335, z, z + 4.23)
            if k == 2:
                # The full-height wall below stops at the final landing. Close
                # the 2.275 m drop while leaving the upper lounge walk clear.
                shell.box(lime, side * 47.26, 114.247, z + 0.524, 0.099, 3.926, 0.98)
                shell.box(teak, side * 47.26, 114.247, z + 1.03, 0.145, 3.929, 0.06)
                shell.box(teak, 53.36 * side, 115.22, z + 0.501, 0.091, 1.94, 1.002)
            for i in (0, 2, 3):
                shell.box(lime, x - side * 1.647, 106.84 + i * 10.66, z + 2.122, 8.16, 0.161, 4.28)
        shell.finish("Return   /   teaching floors", wings)
        # Offset the ends to meet the actual door centers on the two different grids.
        for x1, x2, yo, end_y in [(36.265, 45.1, 119, 123), (13.95, 45.14, 64.27, 63)]:
            g = Mesh()
            lo, hi = sorted((side * x1, side * x2))
            w = hi - lo
            g.box(roof, (lo + hi) / 2, yo, 4.51, w, 3.127, 0.331)
            g.box(seam, (lo + hi) / 2, yo, 4.303, w, 3.217, 0.12)
            g.box(ivory, (lo + hi) / 2, yo, 4.113, w, 2.906, 0.324)
            g.box(tile, (lo + hi) / 2, yo, 0.012, w, 3.201, 0.072)
            # Roll both existing stone steps into the link over a 2 m apron.
            # Apply the same plan shear as the deck and keep the bays intact.
            for lip, foot in ([(44.165, 42.1)] if yo < 80 else [(37.24, 39.31), (44.165, 42.1)]):
                (a, ha), (b, hb) = sorted(((side * lip, 0.12), (side * foot, 0.047)))
                g.polygon(tile, [(a, -0.014), (b, -0.014), (b, hb), (a, ha)], yo, 3.184)
            n = 9 if yo < 80 else 2
            for j in range(n):
                xx = lo + (j + 0.5) * w / n
                ww = w / n
                for a in (-1, 1):
                    yy = yo + a * 1.239
                    bay = j if side > 0 else n - 1 - j
                    entrance = bay in (1, 3, 7) if yo < 80 else bay == 1
                    r, h, z = (1.099, 0.661, 2.48) if entrance else (0.534, 0.52, 2.837)
                    for sign_x in (-1, 1):
                        g.box(brick, xx + sign_x * (ww / 2 + r) * 0.5, yy, 2.014, ww * 0.5 - r, 0.452, 4.028)
                        base = 0.82 if not entrance else 0
                        g.box(ivory, xx + sign_x * (r + 0.022), yy, (z + base) * 0.5, 0.104, 0.549, z - base)
                    fanwall(g, xx, z, r, h, 4.024, brick, yy, 0.452)
                    g.arch(ivory, xx, yy, z, r - 0.033, h - 0.033, 0.137, 0.561)
                    if not entrance:
                        g.box(brick, xx, yy, 0.436, 2 * r, 0.452, 0.872)
                        g.box(clear, xx, yy, 1.856, 1.068, 0.012, 1.962)
                        g.polygon(
                            clear,
                            [(xx + r * cos(i * pi / 18), z + h * sin(i * pi / 18)) for i in range(19)],
                            yy,
                            0.014,
                        )
                        g.box(trim, xx, yy, 2.093, 0.052, 0.064, 2.504)
                        for height in [1.53, 2.17, 2.837]:
                            g.box(trim, xx, yy, height, 1.05, 0.067, 0.058)
                        g.box(ivory, xx, yy, 0.841, 1.34, 0.598, 0.119)
                    g.box(ivory, xx + ww / 2, yy, 2.014, 0.267, 0.521, 3.973)
            # Shearing in plan keeps the end faces flush against the building walls.
            slope = (end_y - yo) / w
            for i in range(n):
                xx = lo + (i + 0.5) * ww
                g.box(teak, xx, yo, 3.938, 0.462, 0.462, 0.044)
                g.box(lit, xx, yo, 3.904, 0.365, 0.365, 0.032)
                lamp(
                    "Garden passage",
                    wings,
                    (xx, yo + (abs(xx) - x1) * slope, 3.78),
                    0,
                    49,
                    (1, 0.787, 0.518),
                    0.33,
                )
            # The first bay terminates on a chord between two piers of the curved walk.
            for i, (vx, vy, vz) in enumerate(g.v):
                offset = abs(vx) - x1
                skew = max(0, 1 - offset / ww) * (vy - yo) * 1.05 if yo < 80 else 0
                g.v[i] = (vx + side * skew, vy + offset * slope, vz)
            g.finish("Covered link   /   garden gates", wings, bevel=0.013)
    # Academic quadrangle to the west, viewed through the gap between returns.
    for x, y, nx, ny in [(-27, 153, 5, 2), (-27, 140.4, 2, 1)]:
        w, d = nx * 6, ny * 6
        facade(wings, (x - w / 2, y - d / 2), 0, nx, levels=2, entrances=(2,) if nx == 5 else (0,))
        facade(wings, (x + w / 2, y + d / 2), pi, nx, levels=2)
        facade(wings, (x + w / 2, y - d / 2), pi / 2, ny, levels=2)
        facade(wings, (x - w / 2, y + d / 2), -pi / 2, ny, levels=2)
        rooftop(wings, x, y, w, d, 9.34, False)
        g = Mesh()
        g.box(oak, x, y, 0, w - 0.269, d - 0.269, 0.24)
        # Leave a well on the east end for the stair in both north buildings.
        a, b = x - w / 2 + 0.19, x + w / 2 - 0.19
        ya, yb = y - d / 2 + 0.19, y + d / 2 - 0.19
        for x1, x2, y1, y2 in [
            (a, b - 3.655, ya, yb),
            (b - 3.655, b, ya, y - 1.78),
            (b - 3.655, b, y + 2.63, yb),
        ]:
            g.slab(oak, x1, x2, y1, y2, step - 0.12, step + 0.12)
        g.finish("North court   /   floors", wings)


def end_wall(coll, x, y):
    g = Mesh()
    for side in [-1, 1]:
        X = 3.58 * side
        g.box(brick, X, 0.173, 0.364, 4.84, 0.346, 0.728)
        fanwall(g, X, 2.77, 1.08, 1.0, 4.52, brick, 0.17, 0.342)
        sash(g, X, 0.136, 0.728, 2.16, 2.042, 1.0, 3, 3, clear)
        for dx in (-1, 1):
            g.box(brick, X + dx * 1.752, 0.172, 2.622, 1.346, 0.344, 3.796)
        g.box(ivory, 1.192 * side, 0.11, 1.57, 0.194, 0.533, 3.14)
        g.box(ivory, 5.885 * side, 0.1, 2.23, 0.46, 0.57, 4.46)
    g.box(brick, 0, 0.176, 3.782, 2.33, 0.349, 1.51)
    g.box(ivory, 0, 0.036, 4.422, 12.27, 0.662, 0.323)
    g.frustum(roof, 0, 0.07, 4.588, 5.388, 12.51, 1.168, 11.813, 0.18)
    g.finish("Doorway   /   refectory", coll, (x, y, 0), pi, 0.012)


def _oriel_edge(side, radius):
    """Garden-facing half circle with a 24 cm return into the lodge wall."""
    edge = [(side * 0.24, -radius)]
    for j in range(37):
        u = pi * j / 36
        edge.append((-side * radius * sin(u), -radius * cos(u)))
    edge.append((side * 0.24, radius))
    if side > 0:
        edge.reverse()
    return edge


def _oriel_course(g, side, material, profile):
    rings = [[(x, y, z) for x, y in _oriel_edge(side, r)] for z, r in profile]
    n = len(rings[0])
    verts = [point for ring in rings for point in ring]
    faces = []
    for start in range(0, len(verts) - n, n):
        # Smooth only the arc. Both short returns and the back are planar.
        first = len(g.f) + len(faces)
        g.smooth.extend(range(first + 1, first + n - 2))
        for i in range(n):
            a, b = start + i, start + (i + 1) % n
            faces.append((a, b, b + n, a + n))
    faces.append(tuple(reversed(range(n))))
    faces.append(tuple(range(len(verts) - n, len(verts))))
    g.add(material, verts, faces)


def lodge():
    for side in [1, -1]:
        x = side * 51
        facade(pavilion, (x - 6, 48), 0, 2, levels=1)
        end_wall(pavilion, x, 84)

        # Four bays, an open arch at y=75, then the last bay next to the end doors.
        if side < 0:
            facade(pavilion, (x - 6, 84), -pi / 2, 6, levels=1)
            facade(pavilion, (x + 6, 48), pi / 2, 4, levels=1, entrances=(2,))
            facade(pavilion, (x + 6, 78), pi / 2, 1, levels=1)
        else:
            facade(pavilion, (x + 6, 48), pi / 2, 6, levels=1)
            facade(pavilion, (x - 6, 84), -pi / 2, 1, levels=1)
            facade(pavilion, (x - 6, 72), -pi / 2, 4, levels=1, entrances=(1,))
        g = Mesh()
        fanwall(g, 0, 2.52, 2.18, 1.13, 4.55, lime)
        g.arch(teak, 0, 0.17, 2.52, 2.09, 1.046, 0.164, 0.552)
        g.arch(gold, 0, 0.17, 2.52, 2.145, 1.095, 0.023, 0.564)
        for j in (-1, 1):
            g.box(brick, j * 2.59, 0.18, 2.275, 0.82, 0.36, 4.55)
            g.box(teak, j * 2.175, 0.17, 1.31, 0.17, 0.55, 2.42)
            g.box(oak, j * 2.175, 0.17, 2.51, 0.271, 0.667, 0.134)
            g.box(gold, j * 2.175, 0.17, 2.57, 0.29, 0.68, 0.026)
        cap_bay(g, step)
        g.finish("Garden salon   /   open arch", pavilion, (45 * side, 75, 0), -side * pi / 2, 0.006)
        rooftop(pavilion, x, 66, 12, 36, 4.69, False)
        # A projecting semicircular oriel overlooking the stump garden.
        g = Mesh()
        # The lower slab ends flush with the dining floor at the open arch.
        edge = _oriel_edge(side, 5.55)
        count = len(edge)
        verts = [(a, b, z) for z in (-0.045, 0.119) for a, b in edge]
        g.add(
            ivory,
            verts,
            [tuple(reversed(range(count)))]
            + [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)],
        )
        g.add(parquet[2], verts[count:], [tuple(range(count))])
        _oriel_course(g, side, shade, [(4.01, 5.477), (4.319, 5.766)])
        _oriel_course(g, side, ivory, [(4.318, 5.766), (4.923, 5.766), (5.04, 5.839)])
        _oriel_course(g, side, sill, [(5.04, 5.773), (5.1, 5.773)])
        _oriel_course(g, side, roof, [(5.09, 5.54), (5.294, 5.49)])
        g.finish("Round bay   /   flared limestone cornice", pavilion, (45 * side, 74.5, 0), bevel=0.02)
        for a in range(7):
            t = pi * (a + 0.5) / 7
            if side > 0:
                t += pi
            pos = (45 * side + 5.25 * sin(t), 74.5 - 5.25 * cos(t), 0)
            g = Mesh()
            g.box(shade, 0, 0, 0.196, 2.444, 0.34, 0.232)
            if a != 2:
                g.box(brick, 0, 0, 0.674, 2.426, 0.28, 0.742)
                fanwall(g, 0, 2.713, 0.934, 0.922, 4.23, brick, 0, 0.29)
                sash(g, 0, -0.093, 1.045, 1.868, 1.668, 0.92, 2, 1, clear, teak)
            else:
                # Glazed french doors. Preserve the low sill of the garden bay.
                for j in (-1, 1):
                    u = j * 0.475
                    g.box(grille_lodge, u, 0, 0.792, 0.946, 0.136, 1.028)
                    g.box(clear, u, 0, 2.271, 0.864, 0.037, 1.944)
                    for k in (-1, 1):
                        g.box(teak, u + k * 0.434, 0, 1.78, 0.078, 0.172, 3)
                        g.box(teak, u, k * 0.075, 0.793, 0.744, 0.034, 0.832)
                        g.box(oak, u, k * 0.094, 0.793, 0.644, 0.033, 0.738)
                        g.box(gold, j * 0.142, k * 0.113, 1.512, 0.041, 0.077, 0.372)
                    for z in (1.304, 1.931, 2.578, 3.246):
                        g.box(teak, u, 0, z, 0.892, 0.093, 0.054)
                    g.box(teak, u, 0, 2.271, 0.038, 0.055, 1.949)
                g.box(brick, 0, 0, 3.749, 1.9, 0.28, 0.974)
                g.box(ivory, 0, -0.334, 3.291, 2.441, 0.881, 0.191)
            for s in [-1, 1]:
                g.box(brick, s * 1.067, 0, 2.195, 0.301, 0.289, 3.769)
            g.finish("Round bay   /   segment", pavilion, pos, t, 0.013)
        g = Mesh()
        g.box(lime, x, 66, 4.387, 11.62, 35.5, 0.288)
        woven_floor(g, x - 5.81, x + 5.81, 48.26, 83.74, 0.12, bedded=True)
        g.slab(oak, x - 5.895, x + 5.895, 48.2, 83.8, -0.0275, 0.118)
        # Carry the parquet up to the north porch over the exposed 111 mm
        # strip. Keep this stone saddle separate from the door assembly.
        g.slab(ivory, x - 1.7175, x + 1.7175, 83.73, 83.925, -0.017, 0.12)
        for i in (-1, -2):
            vx, vy, _ = g.v[i]
            g.v[i] = (vx, vy, 0.1355)
        g.finish("Garden room   /   floor and ceiling", pavilion)
    # The west tables and the bay seating are installed together in foodhall.
    for s in [-1]:
        g = Mesh()
        x = 51 * s
        for j in range(7):
            y = 53.11 + j * 3.77
            for t in [-1, 1]:
                X = x + 2.28 * t
                # The stem terminates inside the matching ceiling cup in
                # foodhall. Close the former 2 mm light leak at the shade rim.
                g.turn(iron, X, y, [(3.449, 0.073), (3.457, 0.072), (3.482, 0.041),
                                      (3.49, 0.041), (3.502, 0.02), (4.014, 0.02)],
                       20, flat_caps=True, caps=(False, True))
                g.turn(teak, X, y, [(3.148, 0.374), (3.155, 0.38), (3.178, 0.367),
                                    (3.27, 0.293), (3.402, 0.146), (3.449, 0.073)],
                       20, caps=(False, False))
                g.turn(lit, X, y, [(3.094, 0.283), (3.104, 0.323), (3.148, 0.374)],
                       20, flat_caps=True, caps=(True, False))
                lamp(
                    "Lunch   /   opal light",
                    pavilion,
                    (X, y, 3.038),
                    87,
                    92,
                    (1, 0.874, 0.714),
                    1.73,
                    "AREA",
                )
        g.box(teak, x, 80.68, 0.64, 7.19, 1.276, 1.04)
        g.box(ivory, x, 80.68, 1.183, 7.41, 1.419, 0.108)
        g.box(sage, x, 79.981, 0.624, 7.12, 0.146, 0.806)
        g.box(blonde, x, 80.9, 3.65, 11.497, 2.147, 0.746)
        g.box(teak, x, 79.795, 3.676, 11.453, 0.092, 0.482)
        for i in range(4):
            X = x + (i - 1.5) * 1.691
            g.box(iron, X - 0.841, 80.31, 2.255, 0.05, 0.067, 2.05)
            g.box(lit, X, 80.57, 3.228, 1.463, 0.14, 0.106)
            g.box(clear, X, 80.31, 1.89, 1.642, 0.033, 0.721)
            g.box(steel_lodge, X, 80.421, 1.27, 1.498, 0.626, 0.101)
            # Nested empty plates share a foot ring, with just one exposed
            # well. These are part of the island, separate from meal props.
            profile = [(1.321, 0.162)]
            for k in range(10):
                z = 1.321 + k * 0.022
                profile.extend([(z + 0.019, 0.208), (z + 0.022, 0.207), (z + 0.022, 0.162)])
            profile[-1:] = [(1.542, 0.201), (1.526, 0.156)]
            g.turn(ivory, X + 0.372, 80.57, profile, 20, flat_caps=True)
        g.box(iron, x + 3.38, 80.31, 2.255, 0.05, 0.067, 2.05)
        # Lock the former effective cabinet bevel (Blender's overlap clamp
        # measured 6.17924 mm). Rolled plate rims must not pinch the cabinet.
        island = g.finish("Refectory   /   service islands and counters", pavilion, bevel=0.00617924)
        island.modifiers["Edge highlights"].angle_limit = 1.5
        text(pavilion, "T R A C E N      •      D I N I N G      H A L L", (x, 79.738, 3.662), 0, 0.261, gold)
    # Doors in the glazed school-facing end, with a short ramp into the dining room.
    for s in [-1, 1]:
        x = s * 51
        g = Mesh()
        g.box(oak, 0, 0, 2.962, 2.436, 0.29, 0.153)
        for side in [-1, 1]:
            g.box(clear, side * 1.048, 0.623, 1.505, 0.064, 1.011, 2.649)
            for h in [0.315, 2.85]:
                g.box(teak, side * 1.048, 0.623, h, 0.103, 1.077, 0.104)
            g.box(teak, side * 1.048, 1.154, 1.573, 0.108, 0.098, 2.643)
            g.box(gold, side * 0.974, 1.073, 1.317, 0.049, 0.097, 0.53)
        g.box(roof, 0, 1.123, 3.27, 3.187, 2.626, 0.176)
        g.box(ivory, 0, 1.219, 0.083, 3.435, 2.616, 0.105)
        g.finish("North doors   /   shelter", pavilion, (x, 84, 0), bevel=0.013)


grille_lodge = mat("Pavilion • entry", "566c77", 0.32)
steel_lodge = mat("Pavilion • stainless steel", "b3b2a7", 0.3, 0.6)


def old_tree():
    # The sawn trunk and radial growth rings share a fluted profile.
    bark = mat("Elm • ridged bark", "503023", grain=23, other="9b693e", bump=0.024)
    heart = mat("Elm • end grain", "bd8952", 0.89, grain=6, other="e7bc74", bump=0.006)
    ring = mat("Elm • sapwood", "a97444")
    g = Mesh()
    n = 96
    vs = []
    fs = []
    for row, (rad, z) in enumerate(
        [(1.05, -0.027), (0.836, 0.087), (0.671, 0.231), (0.568, 0.481), (0.53, 0.836)]
    ):
        for i in range(n):
            t = i * tau / n
            r = rad * (
                1
                + (0.043 + 0.213 * (1 - row / 4)) * cos(8 * t + 0.085 * row)
                + 0.048 * sin(5 * t)
                + 0.018 * cos(21 * t)
            )
            vs.append((r * cos(t), r * sin(t), z + 0.013 * cos(t * 7)))
            if row:
                a = row * n + i
                b = row * n + (i + 1) % n
                fs.append((a - n, b - n, b, a))
    g.add(bark, vs, fs, True)
    # Build the cut face as nested bands. The rings are part of the surface,
    # so none can float over the uneven rim or bridge the hollow.
    outer = vs[-n:]
    strip = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]

    def band(material, radius, height, irregularity=0, smooth=False):
        nonlocal outer
        inner = []
        for i in range(n):
            t = i * tau / n
            r = radius * (1 + 0.031 * sin(5 * t) + 0.017 * cos(8 * t))
            r += irregularity * (0.012 * sin(3 * t) + 0.006 * cos(13 * t))
            inner.append((r * cos(t), r * sin(t), height + 0.013 * cos(7 * t)))
        g.add(material, outer + inner, strip, smooth)
        outer = inner

    for radius in (0.461, 0.425, 0.392, 0.365, 0.331, 0.293, 0.264):
        band(heart, radius, 0.836)
        band(ring, radius - 0.004, 0.836)
    band(heart, 0.236, 0.836, 1)
    band(ring, 0.217, 0.817, 1)
    band(bark, 0.204, 0.757, 1, True)
    band(bark, 0.218, 0.516, 0.7, True)
    band(bark, 0.179, 0.339, 0.5, True)
    g.add(bark, outer, [tuple(range(n))])
    for j in range(8):
        t = tau * j / 8
        g.rod(
            bark,
            (0.374 * cos(t), 0.374 * sin(t), 0.321),
            (1.28 * cos(t), 1.28 * sin(t), -0.023),
            0.202,
            14,
            0.046,
        )
    g.finish("Stump   /   heartwood, growth rings and root flare", stump, (-32.75, 75.71, 0))
    # Small white flowers are common across the landscape references.
    g = Mesh()
    for j in range(24):
        x = rng.uniform(-0.62, 0.62)
        y = rng.uniform(-0.49, 0.49)
        z = rng.uniform(0.07, 0.166)
        g.rod(green, (x + 0.04, y, 0), (x, y, z), 0.002, 4)
        for i in range(5):
            t = i * tau / 5
            g.ell(daisy, x + 0.014 * cos(t), y + 0.014 * sin(t), z, 0.009, 0.009, 0.006, 5)
        g.ell(gold, x, y, z, 0.007, 0.007, 0.008, 6)
    flowers = g.finish("Wild daisies", stump, (-34, 76.73, 0))
    for i in range(67):
        t = tau * rng.random()
        r = rng.uniform(1.89, 7.06)
        instance(flowers, "Wild daisies", (-32.75 + r * cos(t), 75.71 + r * sin(t), 0), t)
    tree(-25, 71, 11.6, 651, True, stump)
    tree(-36.3, 82.1, 9.88, 952, True, stump)


def perimeter():
    g = Mesh()
    for s in [-1, 1]:
        for i in range(15):
            x = s * (31 + i * 10)
            g.box(red, x, 0, 1.18, 10, 0.46, 1.96)
            g.box(shade, x, 0, 0.12, 10, 0.51, 0.24)
            g.box(ivory, x, 0, 2.23, 10, 0.55, 0.14)
            g.box(red, x + s * 5, 0, 1.219, 0.72, 0.634, 2.438)
            g.box(ivory, x + s * 5, 0, 2.477, 0.846, 0.766, 0.106)
        g.slab(paving, 26 * s, 176 * s, -6, 0, -0.063, 0.04)
        g.slab(red, 175.99 * s, 176.41 * s, 0, 161, -0.045, 2.07)
        g.slab(ivory, 175.91 * s, 176.48 * s, 0, 161, 2.07, 2.22)
        g.slab(asphalt, s * 245, s * 254, -173, 432, -0.046, 0.013)
        g.box(asphalt, 0, (-169 if s < 0 else 430), 0.009, 501, 9, 0.016)
    g.box(asphalt, 0, -13.86, 0.005, 494, 15.72, 0.034)
    # Leave explicit soil openings between the kerb and the residence edge.
    # South tree wells align with their trunk centres and sit below the flags.
    root_y = -24.188
    g.slab(paving, -245.5, 245.5, -25.995, root_y - 1, -0.015, 0.045)
    g.slab(paving, -245.5, 245.5, root_y + 1, -21.725, -0.015, 0.045)
    last = -245.5
    for x in [*range(-160, 0, 20), *range(20, 161, 20)]:
        g.slab(paving, last, x - 1, root_y - 1, root_y + 1, -0.015, 0.045)
        garden["place"]("Street   /   cast iron root guard", garden["tree_pit"], streets, (x, root_y, 0.004))
        last = x + 1
    g.slab(paving, last, 245.5, root_y - 1, root_y + 1, -0.015, 0.045)
    for x in range(-244, 245, 9):
        g.box(trim, x, -13.88, 0.025, 4.23, 0.121, 0.004)
    for y in [-6.4, -21.3]:
        g.box(trim, 0, y, 0.025, 493, 0.15, 0.005)
    for i in range(15):
        g.box(trim, -0.12, -6.81 - i, 0.028, 5.72, 0.506, 0.005)
    g.finish("Boundary   /   brick garden walls and school crossing", streets)
    g = Mesh()
    for s in [-1, 1]:
        for i in range(16):
            x = (i * 10 + 20) * s
            g.box(kerb, x, -5.97, 0.034, 9.98, 0.196, 0.091)
            g.box(kerb, x, -21.77, 0.034, 9.98, 0.196, 0.091)
            g.box(iron, x, -6.18, 0.033, 0.606, 0.28, 0.019)
            for end in (-0.28, 0.28):
                g.box(sill, x + end, -6.18, 0.047, 0.035, 0.255, 0.012)
                for y in (-6.08, -6.28):
                    g.turn(iron, x + end, y, [(0.053, 0.011), (0.056, 0.008)], 6, flat_caps=True)
            for j in range(8):
                g.box(sill, x - 0.245 + j * 0.07, -6.18, 0.047, 0.019, 0.233, 0.012)
            if i % 2 == 0:
                tree(x, root_y, rng.uniform(7.4, 10.4), i + 300 + int(s), group=planting)
    grates = g.finish("Street   /   curbs and drain grates", streets, bevel=0.005)
    grates.modifiers[0].segments = 1


def path_network():
    g = Mesh()
    for side in [-1, 1]:
        x = 77 * side
        g.box(tile, x, 96, -0.011, 6.5, 186, 0.092)
        g.slab(paving, side * 47, side * 85, 85.0, 89.0, -0.034, 0.039)
        g.slab(tile, side * 38.9, side * 44.47, 66.91, 160.26, -0.037, 0.031)
        for y in [18, 33.3, 43.43, 91.61, 156.68]:
            g.slab(tile, side * (16.46 if y < 45 else 41.71), side * 77, y - 1.68, y + 1.68, -0.024, 0.032)
        for y in [11, 26.44, 59.81, 67.36, 114.9, 119.44, 154]:
            g.box(tile, side * 72.37, y, -0.017, 25.28, 3.11, 0.108)
        g.slab(tile, side * 24.33, side * 27.22, 8, 63.92, -0.042, 0.033)
        g.slab(tile, side * 60.16, side * 63.62, 8, 154, -0.033, 0.031)
        g.slab(tile, side * 6.21, side * 40, 134, 137, -0.03, 0.029)
        for Y in [99, 141]:
            g.slab(tile, side * 58.67, side * 60.21, Y - 1.53, Y + 1.53, -0.028, 0.043)
    g.slab(tile, -170, 169, 184.0, 189.1, -0.026, 0.031)
    g.slab(tile, -148, -73, 161.97, 166.3, -0.023, 0.03)
    g.slab(tile, -130, -124, 159.75, 184.01, -0.03, 0.028)
    g.slab(tile, -72.9, -69.86, 156.22, 185.0, -0.04, 0.034)
    g.slab(tile, 9.78, 15.62, 135, 184, -0.037, 0.032)
    g.slab(paving, -15.1, 75.41, 159.21, 162.71, -0.04, 0.042)
    g.slab(tile, -18.26, 44.4, 171.71, 176.6, -0.041, 0.032)
    g.finish("Campus   /   paths to fields and stands", ways)
    standard = next(o for o in bpy.data.objects if o.name.startswith("Hexagonal garden light"))
    for s in [-1, 1]:
        for x0 in [73.47, 38.65]:
            for y in range(14, 187 if x0 > 70 else 149, 18):
                if x0 < 40 and y < 70 or s < 0 and x0 < 40 and y > 130:
                    continue
                if abs(y - 87) < 2.5 or (x0 < 40 and y == 122):
                    continue
                x = s * x0
                instance(standard, "Park light", (x, y, 0), 0, ways)
                lamp("Path   /   evening", ways, (x + 0.28, y, 3.87), 0, 96, (1, 0.727, 0.48), 0.35)
    # The east branch of the cross-walk leads to the stands.
    for x, y, ang, label in [
        (37.23, 84.12, pi / 2, "TRAINING TRACK    >"),
        (73.08, 90.15, 0, "TRAINING TRACK"),
        (-39.08, 89.74, 0, "WEST GARDEN"),
        (72.36, 154.23, 0, "GRANDSTAND"),
    ]:
        g = Mesh()
        for q in [-0.866, 0.866]:
            g.turn(iron, q, 0, [(0, 0.044), (2.355, 0.044)])
        g.box(sign, 0, 0, 2.04, 2.2, 0.095, 0.514)
        g.box(gold, 0, -0.05, 2.04, 2.173, 0.012, 0.478)
        g.box(sign, 0, -0.061, 2.04, 2.142, 0.012, 0.447)
        g.finish("Wayfinding   /   " + label, ways, (x, y, 0), ang, 0.007)
        text(ways, label, (x + 0.073 * sin(ang), y - 0.073 * cos(ang), 2.04), ang, 0.143, ivory)


def copses():
    def grove(x, y, r):
        tree(x, y, r, rng.randrange(104674), group=planting)

    for s in [-1, 1]:
        for x0 in [29.74, 40.12, 54.3, 68.74]:
            for y in [8.1, 13.5, 23.4, 29.4, 39.22, 49, 56, 61.4]:
                if x0 == 54.3 and y >= 48:
                    continue
                if x0 in (40.12, 54.3) and y < 41 or x0 == 29.74 and y == 8.1:
                    continue
                # The paired garden links occupy the full depth at Y 63.
                # Keep the random draws stable for the remaining tree belts.
                tx = x0 * s + rng.uniform(-0.9, 0.9)
                ty = y
                if y == 61.4 and x0 < 42:
                    tx, ty = 20.35 * s, (37.45 if x0 < 35 else 49.11)
                elif x0 == 40.12 and y in (49, 56):
                    tx = 36.8 * s
                if x0 == 29.74 and y == 13.5:
                    tx, ty = 29.06 * s, 11.326
                grove(tx, ty, rng.uniform(7.1, 12.1))
        for x0 in [68.8, 82.36]:
            for y in range(71, 183, 8):
                if x0 > 80 and s < 0:
                    continue
                if min(abs(y - path) for path in [85, 91, 114, 119, 155, 164]) < 3.44:
                    continue
                x = x0 * s + rng.uniform(-1.3, 1.3)
                # The rehearsal hall occupies the end of the west belt. Keep
                # both trees and their seeds on the lawn across the walk.
                if s < 0 and y in (159, 175):
                    x, y = -85, 170.25 if y == 159 else 179
                grove(x, y, rng.uniform(6.8, 11.8))
        for x, y in [
            (26.2, 99),
            (32.13, 79.64),
            (27.49, 71.51),
            (34.68, 106.32),
            (63.6, 169.5),
            (19.76, 165.4),
            (30.76, 178.3),
        ]:
            if s < 0 and ((x < 35 and y < 90) or y > 162):
                continue
            # Keep the pergola clear of the two canopy envelopes.
            if s > 0 and y == 99:
                x, y = 26.22, 96.43
            if s > 0 and y == 106.32:
                x, y = 36.561, 106.8
            grove(s * x, y, rng.uniform(7.7, 11.82))
        for i in range(20):
            x = rng.uniform(25, 70)
            if 43 < x < 59:
                continue
            shrubbery = garden["place"](
                "Boxwood   /   lodge",
                rng.choice(garden["hedge"]),
                planting,
                (s * x, 5.51, 0),
                rng.random() * tau,
            )
            shrubbery.scale = (1.91, 1.44, 1.26)
        # Glades edge the site. Use three reusable light meshes for distant foliage.
        for j in range(76):
            y = rng.uniform(2, 171)
            grove(s * rng.uniform(180, 235), y, rng.uniform(8.5, 18.7))
        for j in range(82):
            x = rng.uniform(218, 241)
            grove(s * x, rng.uniform(171, 416), rng.uniform(9.42, 18.61))
        for j in range(65):
            x = rng.uniform(0, 218) * s
            grove(x, rng.uniform(401, 423), rng.uniform(8.6, 18.4))
        for j in range(23):
            x = s * rng.uniform(235, 241)
            grove(x, rng.uniform(-163, -27), rng.uniform(8.01, 17.6))
        for j in range(15):
            grove(s * rng.uniform(93, 174), rng.uniform(167, 182), rng.uniform(7, 10))
    for j in range(52):
        grove(rng.uniform(-132, 133), rng.uniform(-163, -160), rng.uniform(9.0, 14.9))


ranges()
lodge()
old_tree()
perimeter()
path_network()
copses()

STUDIES = [
    ("stump", "25   /   The old stump", (-28.09, 81.88, 1.32), (-34.71, 72.03, 1.42), 22),
    ("lunch", "26   /   Refectories", (-55.23, 70.132, 1.63), (-50.54, 79.813, 1.88), 21),
    ("roof", "27   /   Above the school", (25.496, 117.423, 15.26), (29.041, 126.9, 15.426), 22),
    ("alley", "28   /   East garden lane", (41.78, 95.44, 1.7), (41.81, 126.71, 2.68), 24, 0.106),
    ("trackway", "29   /   Promenade to the track", (77.3, 118.75, 1.68), (77.8, 170.7, 2.95), 26, 0.024),
]
