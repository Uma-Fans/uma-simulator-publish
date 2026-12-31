"""Outdoor bandshell, stage and terraced seating."""

from itertools import pairwise
from math import cos, pi, sin

from sports.architecture import arch_panel, emblem, masonry
from sports.site import (
    Part,
    balustrade,
    black,
    brass,
    brick,
    cream,
    grass,
    lead,
    light,
    luminaire,
    mat,
    rail,
    rock,
    row,
    silver,
    steel,
    steps,
    stone,
    theatre,
    wood,
)


def plaza(p, terra):
    # Cut each course across the porcelain inlays. Only the bed has an
    # underside. A continuous support sits 2 mm below even the smallest tile.
    rosa = masonry("Piazza • sandstone", "d99d77", "efbd98", "995b47", (0.25, 0.25), 0.005, 0)
    pearl = masonry("Piazza • porcelain", "f5dfc4", "fdfada", "b57f62", (0.25, 0.25), 0.005, 0)
    p.cube((0, -18.5, 0.02), (66, 49, 0.04), terra)
    inlays = []
    for x in (-23.5, 23.5, -13, 13, -1, 1):
        inlays.append((x - 0.25, x + 0.25, -40.5, -1.5))
        for j in range(11 if x != 1 else 0):
            u = x - 1 if x > 0 else x + 1
            y = -6 - 3 * j
            inlays.append((u - 0.75, u + 0.75, y - 0.25, y + 0.25))
    for y in (-40, -35, -30, -25, -20, -15, -10):
        inlays.append((-23.75, 23.75, y - 0.125, y + 0.125))
        for x in (-22, -12, 12, 22):
            inlays.append((x - 0.5, x + 0.5, y - 1.11, y - 0.11))
    rows = {-41.0, -2.0} | {v for rect in inlays for v in rect[2:]}
    z = 0.042
    for y0, y1 in pairwise(sorted(rows)):
        active = [(left, right) for left, right, a, b in inlays if a <= y0 and y1 <= b]
        cuts = {-23, 23} | {v for bounds in active for v in bounds}
        for x0, x1 in pairwise(sorted(cuts)):
            if any(left <= x0 and x1 <= right for left, right in active):
                m = pearl
            elif -23 <= x0 and x1 <= 23 and -41 <= y0 and y1 <= -2:
                m = rosa
            else:
                continue
            p.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), m)


def bandshell():
    origin = (106, 119, 0)

    def place(p, label, bev=0):
        return p.finish(theatre, label, origin, pi / 2, bev)

    p = Part()
    terra = masonry("Piazza • red ochre", "b5674a", "d58e6a", "915443", (0.25, 0.25), 0.006, 0)
    plaza(p, terra)
    p.cube((0, -0.25, 0.42), (26, 11.7, 0.8), brick)
    p.cube((0, -0.23, 0.842), (26.38, 11.92, 0.065), cream)
    p.cube((0, -6.11, 0.51), (25.9, 0.04, 0.42), lead)
    p.cube((0, -6.13, 0.76), (26, 0.065, 0.065), light)
    for i in range(-13, 14):
        p.cube((i * 0.95, -6.147, 0.463), (0.057, 0.06, 0.60), brass)
    for s in (-1, 1):
        steps(p, (s * 11.6, -7.71), 2.82, 0.305, 0.167, 5, 0.04)
        p.cube((s * 13.12, -6.85, 0.25), (0.21, 1.51, 0.49), cream)
    p.cube((0, 5.54, 2.36), (19, 0.62, 4.38), brick)
    arch_panel(p, 5.54, 0.61, -9.5, 9.5, lambda x: 4.5, lambda x: 6.15 - 0.0175 * x * x, brick)
    for z in (1.52, 2.28, 3.04, 3.8):
        p.cube((0, 5.2, z), (19, 0.087, 0.175), cream)
    arch_panel(p, 5.46, 0.69, -5.28, 5.28, lambda x: 4.47, lambda x: 7.02 - x * x * 0.029, brick)
    for i, m in enumerate((rock, stone, cream, brass, cream)):
        w = 4.13 - 0.24 * i
        arch_panel(
            p,
            5.08 - 0.103 * i,
            0.194,
            -w,
            w,
            lambda x, i=i: 0.873 - i * 0.0013,
            lambda x, i=i: 4.69 - 0.194 * i - x * x * 0.069,
            m,
        )
    emblem(p, (0, 4.532, 2.186), 0.86)
    for s in (-1, 1):
        for x, y, r, h in ((4.95, 3.9, 0.847, 6.21), (9.74, 3.1, 0.485, 4.89), (11.77, -3.98, 0.52, 4.52)):
            p.pole(x * s, y, 0.82, h, r, brick, 36)
            p.pole(x * s, y, 0.87, 1.09, r + 0.065, stone, 36)
            for z in (h - 1.93, h - 1.18, h - 0.26):
                p.pole(x * s, y, z, z + 0.23, r + 0.008, cream, 36)
            p.pole(x * s, y, h - 0.08, h + 0.14, r + 0.113, stone, 36)
    place(p, "Theatre • tile plaza, proscenium & medallion", 0.009)

    # The front facets splay out from the main arch, and lift towards the audience.
    p = Part()

    def shell(x, y, zone):
        return 7.99 - 0.157 * y - 0.0216 * x * x - 0.49 * zone

    intervals = [(-0.464, 0.464, 0), (-0.818, -0.464, 1), (0.464, 0.818, 1), (-1, -0.818, 2), (0.818, 1, 2)]
    for left, right, k in intervals:
        edge = -7.43 + k * 0.75
        forward = (5.28 - edge) / 12

        def segment(y0, y1, lo, hi, m, left=left, right=right, k=k):
            slices = []
            for i in range(21):
                t = left + (right - left) * i / 20
                section = []
                for y, z in [(y0, lo), (y1, lo), (y1, hi), (y0, hi)]:
                    x = t * (12.57 - 0.28 * y)
                    section.append((x, y, shell(x, y, k) + z))
                slices.append(section)
            p.profile(slices, m)

        for j in range(12):
            y0 = edge + j * forward
            segment(y0, y0 + forward, -0.107, 0.222, cream if (k == 0 or j % 2 == 0) else brick)
            segment(y0, y0 + 0.032, -0.127, -0.107, stone)
        segment(edge, 5.3, 0.222, 0.384, lead)
        segment(edge - 0.16, edge, -0.24, 0.457, lead)
        segment(edge - 0.241, edge - 0.16, -0.284, -0.19, steel)
        segment(edge - 0.214, edge - 0.16, 0.339, 0.521, steel)
        for i in range(16):
            t = left + (right - left) * i / 15
            x = t * (12.57 - 0.28 * edge)
            p.cube(
                (x, edge - 0.184, shell(x, edge, k) + 0.058),
                (0.067, 0.091, 0.588),
                black,
                (0, 0.043 * x, 0),
            )
        for y0 in (-4.58, -1.41, 1.76, 4.11):
            for i in range(3 if k == 0 else 1):
                t = (left + right) * 0.5 + (i - 1) * 0.265 if k == 0 else (left + right) * 0.5
                x = t * (12.57 - 0.28 * y0)
                z = shell(x, y0, k) - 0.135
                p.pole(x, y0, z - 0.081, z + 0.048, 0.185, silver, 16)
                p.pole(x, y0, z - 0.094, z - 0.074, 0.134, light, 16)
        # Standing seams and fascia at each distinct shell height.
        for t in (left, right):
            slices = []
            for i in range(9):
                y = edge + (5.35 - edge) * i / 8
                x = t * (12.57 - 0.28 * y)
                z = shell(x, y, k)
                slices.append(
                    [(x + u, y, z + v) for u, v in [(-0.054, -0.21), (-0.054, 0.415), (0.054, 0.415), (0.054, -0.21)]]
                )
            p.profile(slices, lead)
    place(p, "Theatre • five fan vaults and soffit lights")
    for x in (102, 108):
        luminaire(theatre, "Stage wash", (x, 119, 6.25), 540, 4)
    # Slatted picnic benches, low freestanding feet with silver fixings.
    p = Part()

    def plank(x, y, z, w, d, h, bevel, material):
        # Make one long flat on each side and bevel the end grain separately.
        # A global modifier would also round the tiny bolt heads on all 40 copies.
        slices = []
        for offset, inset in ((-w / 2, bevel), (-w / 2 + bevel, 0), (w / 2 - bevel, 0), (w / 2, bevel)):
            u, v, r = d / 2 - inset, h / 2 - inset, bevel - inset * 0.5
            section = (
                (-u + r, -v),
                (u - r, -v),
                (u, -v + r),
                (u, v - r),
                (u - r, v),
                (-u + r, v),
                (-u, v - r),
                (-u, -v + r),
            )
            slices.append([(x + offset, y + dy, z + dz) for dy, dz in section])
        p.profile(slices, material)

    for y in (-0.117, 0.117):
        plank(0, y, 0.464, 7.85, 0.224, 0.082, 0.008, wood)
    for x in (-3.52, -1.16, 1.16, 3.52):
        plank(x, 0, 0.2335, 0.087, 0.139, 0.299, 0.006, lead)
        plank(x, 0, 0.063, 0.17, 0.49, 0.042, 0.005, silver)
        plank(x, 0, 0.403, 0.15, 0.38, 0.04, 0.005, steel)
        for y in (-0.15, 0.15):
            p.pole(x, y, 0.505, 0.511, 0.019, silver, 10, 0.014)
    row(
        p,
        theatre,
        "Bench • oiled slats",
        [
            ((117 + pitch * j, 119 + s * x, 0), pi / 2)
            for j in range(10)
            for x, pitch in ((5.7, 2.66), (16.92, 1.96))
            for s in (-1, 1)
        ],
    )
    # Grass banks and the pair of side stairs visible behind the stage.
    p = Part()
    landing_y, landing_depth, landing_z = 15.6, 2.45, 4.36
    foot_y, foot_z, count = 2.22, 0.028, 30
    going = (landing_y - landing_depth / 2 - foot_y) / count
    rise = (landing_z - foot_z) / count
    for side in (-1, 1):
        for i in range(15):
            z = (i + 1) * 0.288
            y = 2.98 + i * 0.787
            for centre, width in ((15.805, 5.61), (27.33, 13.24)):
                p.cube((side * centre, y, z / 2), (width, 0.79, z), brick)
                p.cube((side * centre, y, z + 0.014), (width, 0.83, 0.066), grass)
            p.cube((side * 12.23, 6.95 + i * 0.51, z / 2), (1.48, 0.516, z), brick)
            p.cube((side * 12.23, 6.95 + i * 0.51, z + 0.023), (1.48, 0.516, 0.071), grass)
        p.cube((side * 23.45, landing_y, landing_z / 2), (21, landing_depth, landing_z), stone)
        balustrade(p, (side * 12.7, 15.82), (side * 33.9, 15.82), 11, landing_z)
        steps(p, (side * 19.66, foot_y), 2.1, going, rise, count, foot_z)
        for i in range(5):
            post_y = 2.57 + i * 2.95
            tread = int((post_y - foot_y) / going) + 1
            p.pole(side * 19.66, post_y, foot_z + tread * rise, 1.04 + i * 1.085, 0.037, silver)
        p.rod((side * 19.66, 2.54, 1.04), (side * 19.66, 14.38, 5.42), 0.04, rail)
    p.cube((0, 11.15, 2.14), (23.02, 10.94, 4.29), grass)
    for i in range(7):
        p.cube((0, -42.5 - i * 0.5, 0.016), (23 - i * 3, 0.534, 0.029), terra)
    place(p, "Theatre • orchard terraces")
    p = Part()
    # Radial stepped seating, with two openings to the surrounding promenade.
    seat = mat("Auditorium • burgundy clay", "a64b4c", shade="b65957", scale=0.74)
    for k in range(6):
        a0 = (k - 3) * 0.39 + 0.028
        a1 = (k - 2) * 0.39 - 0.028
        for j in range(12):
            r = 42.8 + j * 0.918
            z = 0.31 * (j + 1)

            def sector(a, b, r0, r1, z0, z1, m):
                slices = []
                for i in range(11):
                    a2 = a + (b - a) * i / 10
                    slices.append(
                        [(d * sin(a2), -d * cos(a2), h) for d, h in [(r0, z0), (r1, z0), (r1, z1), (r0, z1)]]
                    )
                p.profile(slices, m)

            sector(a0, a1, r, r + 0.919, 0, z, seat)
            sector(a0, a1, r, r + 0.236, z, z + 0.038, wood)
            for i in range(2):
                sector(a0 - 0.056, a0, r + i * 0.459, r + (i + 1) * 0.459, 0, z + 0.155 * (i - 1), cream)
                if k == 5:
                    sector(a1, a1 + 0.056, r + i * 0.459, r + (i + 1) * 0.459, 0, z + 0.155 * (i - 1), cream)
        for i in range(9):
            a = a0 + (a1 - a0) * i / 8
            p.pole(53.6 * sin(a), -53.6 * cos(a), 3.72, 4.68, 0.03, lead)
            if i:
                b = a - (a1 - a0) / 8
                for z in (4.21, 4.68):
                    p.rod((53.6 * sin(a), -53.6 * cos(a), z), (53.6 * sin(b), -53.6 * cos(b), z), 0.024, steel)
    p.v = [(0.695 * x, y, z) for x, y, z in p.v]
    place(p, "Theatre • upper circle and radial aisles")
