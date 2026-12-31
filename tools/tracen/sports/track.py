"""Training ovals, the grandstand and lighting towers."""

import math
from math import cos, pi, sin

from craft import lamp as make_light
from mathutils import Vector
from sports.site import (
    CY,
    H,
    Part,
    apron,
    arena,
    balustrade,
    black,
    brick,
    concrete,
    cream,
    dirt,
    flood,
    glass,
    grass,
    green,
    iron,
    lead,
    light,
    mat,
    race,
    rail,
    red,
    rnd,
    rock,
    row,
    sand,
    signage,
    silver,
    steel,
    step,
    steps,
    stone,
    towers,
    turf,
    yellow,
)


def oval(r, half=H, y0=CY, x0=0, n=128):
    for s in (1, -1):
        for i in range(n + 1):
            a = (i / n - 0.5) * pi
            yield x0 + s * (half + r * cos(a)), y0 + s * r * sin(a)


def strip(p, a, b, z, m, *params):
    verts = [(x, y, z) for radius in [a, b] for x, y in oval(radius, *params)]
    n = len(verts) // 2
    p.add(verts, [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], m)


def course():
    # Fill every concentric strip explicitly for clean contact at each change in footing.
    p = Part()
    for a, b, material in [
        (84, 88, turf),
        (74, 84, dirt),
        (70, 74, grass),
        (51, 55, grass),
        (41, 51, sand),
        (38, 41, turf),
        (32, 38, apron),
    ]:
        strip(p, a, b, 0.052, material)
    for i in range(10):
        strip(p, 55 + i * 1.5, 55 + (i + 1) * 1.5, 0.052, green if i % 2 else grass)
    outline = list(oval(32))
    p.add(
        [(x, y, 0.052) for x, y in outline] + [(0, CY, 0.052)],
        [(len(outline), i, (i + 1) % len(outline)) for i in range(len(outline))],
        turf,
    )
    p.finish(race, "Main oval • cinder, turf and sand")
    p = Part()
    for side in [-1, 1]:
        for x0, half in [(-65, 34), (16, 18), (84, 26)]:
            strip(p, 8, 11, 0.058, dirt if side > 0 else sand, half, CY + side * 14, x0, 36)
            strip(p, 10.9, 11, 0.06, cream, half, CY + side * 14, x0, 36)
    p.finish(race, "Six warmup circuits")
    # One section on straights and bends. Rounding is cut within the
    # existing rail envelope, so the two crossings retain their full width.
    # Keep each edge facet below the occluder threshold even on the
    # 248 m back straight. Only the four broad faces cast solid occlusion.
    section = (
        (-0.048, 1.06), (-0.056, 1.068), (-0.056, 1.207), (-0.052, 1.216),
        (-0.043, 1.22), (0.043, 1.22), (0.052, 1.216), (0.056, 1.207),
        (0.056, 1.068), (0.048, 1.06),
    )
    for radius, postmat, angled in [
        (84, rail, False),
        (74, steel, False),
        (70, rail, False),
        (55, iron, True),
        (51, rail, False),
        (41, yellow, False),
        (38, yellow, False),
    ]:
        p = Part()
        for s in (1, -1):
            for lo, hi in [(-H, -80), (-76, 76), (80, H)] if s == 1 else [(-H, H)]:
                y = CY - radius * s
                p.profile([[(x, y - d, z) for d, z in section] for x in (lo, hi)], rail)
                n = round((hi - lo) / 3.4)
                for i in range(n + 1):
                    X = lo + (hi - lo) * i / n
                    p.pole(X, y, 0.051, 1.085, 0.041, postmat, 8)
                    if angled:
                        p.rod((X, y + 0.48, 0.055), (X, y, 0.95), 0.041, iron)
                        p.pole(X, y, 0.94, 1.08, 0.062, silver)
            n = round(pi * radius / 3.4)
            sections = []
            for i in range(n + 1):
                a = (i / n - 0.5) * pi

                def point(r, z, s=s, a=a):
                    return s * (H + r * cos(a)), CY + s * r * sin(a), z

                sections.append([point(radius + d, z) for d, z in section])
                if 0 < i < n:
                    p.rod(point(radius, 0.051), point(radius, 1.09), 0.042, postmat)
                    if angled:
                        p.rod(point(radius - 0.48, 0.055), point(radius, 0.95), 0.04, iron)
                        p.rod(point(radius, 0.94), point(radius, 1.08), 0.062, silver)
            p.profile(sections, rail)
        p.finish(race, f"Guides • R{radius} m")
    # Measured furlong boards on the inner lawn, facing the incoming runner.
    p = Part()
    p.pole(0, 0, 0.052, 0.093, 0.154, red, 16, 0.141)
    p.pole(0, 0, 0.093, 0.191, 0.124, rail, 16, 0.086)
    p.pole(0, 0, 0.159, 2.75, 0.072, rail, 16)
    for i in range(4):
        p.pole(0, 0, 0.43 + i * 0.57, 0.7 + i * 0.57, 0.074, red, 16)
    p.rod((-0.049, 0, 2.86), (0.049, 0, 2.86), 0.39, red, 36)
    p.rod((-0.05, 0, 2.86), (0.051, 0, 2.86), 0.33, rail, 36)
    places = []
    for side in [-1, 1]:
        places.extend([((x, CY + side * 53, 0), 0) for x in [-105, -25, 55]])
        places.append(((side * (H + 53), CY, 0), pi / 2))
    row(p, race, "Eight distance boards", places)
    for i, ((x, y, z), ang) in enumerate(places):
        for side in [-1, 1]:
            signage(
                race,
                "Sectional",
                i + 1,
                (x + cos(ang) * side * 0.058, y + sin(ang) * side * 0.058, 2.86),
                0.56,
                ang + side * pi / 2,
                black,
            )
    # Dense blades along the rail verges. Individual tiles share mesh data.
    leaves = [mat("Rye • " + str(i), c, 0.82) for i, c in enumerate(["558936", "8eae3c", "6ca437", "83bb4a"])]
    p = Part()
    for _ in range(2100):
        x, y = rnd.uniform(-2.0, 2.0), rnd.uniform(-0.33, 0.33)
        z = rnd.uniform(0.087, 0.18)
        dx, dy = rnd.uniform(-0.045, 0.045), rnd.uniform(-0.03, 0.03)
        p.add(
            [(x - 0.007, y - 0.003, 0.045), (x + 0.007, y + 0.003, 0.045), (x + dx, y + dy, z)],
            [(0, 1, 2)],
            rnd.choice(leaves),
        )
    row(
        p,
        race,
        "Rail verge • tuft drifts",
        [
            ((x, y, 0), pi * (i % 2))
            for y in (223.1, 233.92, 237, 253, 256, 267.1)
            for i, x in enumerate(range(-122, 124, 4))
            if abs(x) != 78
        ],
    )


def grandstand():
    # The low tunnel passes under the viewing promenade. Steps flank independent
    # banks, so gaps between the seats can be moved without breaking the entry.
    p = Part()
    p.cube((0, 204.25, 0.015), (165, 30.5, 0.054), concrete)
    p.cube((0, 193.5, 0.043), (6, 9, 0.006), stone)
    for side in (-1, 1):
        if side < 0:
            p.cube((-39, 205, 1.56), (72, 9, 3.12), rock)
        else:
            # Leave a 14 m wide store with opening windows beneath the promenade.
            p.cube((7.5, 205, 1.56), (9, 9, 3.12), rock)
            p.cube((50.5, 205, 1.56), (49, 9, 3.12), rock)
            p.cube((19, 209.36, 1.56), (14, 0.28, 3.12), rock)
        p.cube((3 * side, 206.7, 1.46), (0.32, 14.4, 2.92), stone)
        p.cube((3 * side, 206.7, 1.89), (0.36, 14.4, 0.13), steel)
        p.cube((3 * side, 206.7, 0.29), (0.37, 14.4, 0.42), lead)
        p.cube((3 * side, 206.7, 2.53), (0.4, 14.4, 0.08), rail)
        p.cube((side * 78, 204, 0.043), (5, 30, 0.006), stone)
        p.cube((side * 78, 220.25, 0.036), (5, 1.5, 0.072), concrete)
        # Rear access flights and landing balustrades.
        for x in (7, 52, 73) if side > 0 else (-52, -73):
            steps(p, (x, 194.1), 3.2, 0.32, 0.16, 20)
            for s in [-1, 1]:
                xx = x + s * 1.54
                p.rod((xx, 194.25, 1.08), (xx, 200.5, 4.2), 0.034, steel)
                for i in range(6):
                    y = 194.25 + 1.24 * i
                    tread = 0.16 * (1 + int((y - 194.1) / 0.32))
                    p.pole(xx, y, tread, tread + 0.04, 0.058, silver, 10, 0.037)
                    p.pole(xx, y, tread + 0.019, 1.08 + 0.62 * i, 0.022, steel)
        for lo, hi in [(3, 5.4), (8.6, 50.4), (53.6, 71.4)] if side > 0 else [(3, 4), (48, 50.4), (53.6, 71.4)]:
            balustrade(p, (side * lo, 200.55), (side * hi, 200.55), max(1, round((hi - lo) / 2)), 3.2)
        balustrade(p, (75 * side, 200.55), (75 * side, 209.5), 5, 3.2)
        for n in range(4):
            x = side * (4.7 + 23 * n)
            steps(p, (x, 217.5), 3, -0.4, 0.16, 20)
            p.rod((x, 217.34, 1.01), (x, 209.5, 4.16), 0.031, rail)
            for i in range(6):
                y = 217.34 - 1.56 * i
                tread = 0.16 * (1 + int((217.5 - y) / 0.4))
                p.pole(x, y, tread, tread + 0.04, 0.058, silver, 10, 0.037)
                p.pole(x, y, tread + 0.019, 1.01 + 0.63 * i, 0.026, steel)
        for x in (16.2, 39.2, 62.2):
            # Eight courses of washed concrete with a blue anti-slip lip.
            for i in range(8):
                y = 217.0 - i
                z = (i + 1) * 0.4
                p.cube((x * side, y, z / 2), (20, 1, z), rock)
                p.cube((x * side, y + 0.38, z + 0.012), (19.96, 0.235, 0.024), steel)
                p.cube((x * side, y + 0.503, z - 0.105), (19.96, 0.016, 0.185), stone)
                p.cube((x * side, y + 0.509, z - 0.035), (19.96, 0.015, 0.027), rail)
            for sign in [-1, 1]:
                p.beam(
                    (x * side + sign * 9.95, 217.48, 0.23),
                    (x * side + sign * 9.95, 209.5, 3.41),
                    0.12,
                    0.25,
                    rail,
                )
    p.cube((0, 205, 3.15), (150, 9, 0.1), rock)
    p.cube((0, 206.7, 2.95), (6.26, 14.4, 0.38), stone)
    p.cube((0, 213.85, 3.02), (6.3, 0.28, 0.52), cream)
    p.cube((0, 213.95, 3.03), (5.75, 0.14, 0.4), lead)
    p.cube((0, 206.65, 3.172), (5.7, 14.3, 0.06), rock)
    balustrade(p, (-3.07, 209.65), (-3.07, 213.88), 2, 3.2)
    balustrade(p, (3.07, 209.65), (3.07, 213.88), 2, 3.2)
    balustrade(p, (-3.07, 213.88), (3.07, 213.88), 3, 3.2, shared_ends=True)
    balustrade(p, (-3, 199.58), (3, 199.58), 3, 3.2)
    for y in [201, 206, 211]:
        p.cube((0, y, 2.717), (1.37, 0.33, 0.08), light)
    # A single highlight on the 9 mm stair edging avoids rounding over
    # the small anchor collars. The structural posts retain smooth sides.
    landing = p.finish(arena, "Terraces • central underpass, stairs and landings", bev=0.009)
    landing.modifiers[-1].segments = 1
    signage(
        arena,
        "Tunnel lettering",
        "T R A C E N    /    T R A I N I N G   C O U R S E",
        (0, 214.03, 3.03),
        0.201,
        pi,
        rail,
    )
    p = Part()
    # Grandstand extends behind the deck on eleven tapered cantilevers.
    p.cube((-26, 197.75, 1.58), (44, 5.5, 3.16), brick)
    p.cube((-26, 197.75, 3.16), (44, 5.5, 0.08), rock)
    p.cube((-26, 195.23, 5.71), (44, 0.46, 5), brick)
    for i in range(10):
        x = -45.8 + i * 4.4
        p.cube((x, 195.5, 5.78), (4.24, 0.18, 2.49), lead)
        p.cube((x, 195.63, 5.77), (4.02, 0.09, 2.3), glass)
        p.cube((x, 195.69, 5.77), (0.062, 0.082, 2.29), steel)
        p.cube((x, 195.7, 5.77), (4.17, 0.084, 0.053), steel)
    for x in (-47.8, -4.2):
        p.cube((x, 198.5, 5.67), (0.4, 7, 4.94), brick)
        p.cube((x, 198.5, 8.18), (0.5, 7.2, 0.17), rock)
        p.cube((x, 201.85, 5.84), (0.49, 0.36, 5.39), lead)
    for i in range(11):
        x = -48 + i * 4.4
        p.cube((x, 195.85, 5.78), (0.23, 0.51, 5.16), steel)
        p.cube((x, 195.85, 3.49), (0.37, 0.61, 0.57), lead)
        # Cap and gussets around the root of each roof truss. The paired
        # bolt heads sit on the exposed face, away from the rear glazing.
        p.cube((x, 195.89, 7.996), (0.347, 0.594, 0.119), lead)
        for side in (-1, 1):
            p.cube((x + side * 0.129, 196.097, 7.555), (0.038, 0.39, 0.807), lead)
            for z in (7.237, 7.871):
                p.rod((x + side * 0.146, 196.204, z), (x + side * 0.173, 196.204, z), 0.038, silver, 6)
        p.beam((x, 195.87, 8.01), (x, 207.8, 9.72), 0.2, 0.37, steel)
        p.beam((x, 195.87, 7.08), (x, 203.28, 9.04), 0.16, 0.22, steel)
        for j in range(5):
            y = 196.25 + 1.27 * j
            p.beam((x, y, 7.18 + j * 0.335), (x, y + 0.56, 8.08 + j * 0.181), 0.077, 0.071, lead)
    for j in range(6):
        y = 196 + 2.11 * j
        p.cube((-26, y, 8.23 + j * 0.302), (44.57, 0.14, 0.185), lead)
    pitch = math.atan(1.71 / 11.93)
    p.cube((-26, 201.31, 9.16), (45.46, 13.34, 0.24), steel, (pitch, 0, 0))
    for x in range(-48, -3):
        p.cube((x, 201.31, 9.29), (0.054, 13.3, 0.066), silver, (pitch, 0, 0))
    p.cube((-26, 207.92, 10.11), (45.57, 0.26, 0.44), rail)
    p.cube((-26, 207.86, 9.95), (45.57, 0.39, 0.08), silver)
    for x in [-48.72, -3.28]:
        p.cube((x, 201.3, 9.18), (0.24, 13.43, 0.41), rail, (pitch, 0, 0))
    # Raised viewing deck and two flights with handrails.
    p.cube((-26, 201.58, 3.88), (40.4, 12.62, 1.36), rock)
    p.cube((-26, 207.81, 4.61), (40.57, 0.29, 0.48), cream)
    p.cube((-26, 207.97, 4.27), (40.57, 0.065, 0.118), steel)
    balustrade(p, (-46.15, 207.77), (-5.85, 207.77), 20, 4.69)
    for side in (-1, 1):
        x = -26 + side * 20.12
        balustrade(p, (x, 195.9), (x, 203.6), 4, 4.56)
        balustrade(p, (x, 206.7), (x, 207.77), 1, 4.56)
        for j in range(8):
            x = -26 + side * (20.2 + 0.33 * (j + 0.5))
            z = 1.36 - 0.17 * j
            p.cube((x, 205.17, 3.2 + z * 0.5), (0.33, 3.07, z), rock)
            p.cube((x + side * 0.13, 205.17, 3.2 + z + 0.005), (0.059, 3.02, 0.01), rail)
        for y in (203.7, 206.6):
            x1 = -26 + side * 20.2
            x2 = -26 + side * 22.78
            p.rod((x1, y, 5.62), (x2, y, 4.29), 0.034, steel)
            for j in range(3):
                p.pole(x1 + side * j * 1.28, y, 4.55 - 0.64 * j, 5.62 - 0.66 * j, 0.027, steel)
    canopy = p.finish(arena, "Steel cantilever • roof, braces and viewing deck", bev=0.011)
    canopy.modifiers[0].segments = 1
    # Stepped risers descend towards the lawn. Two cross aisles interrupt each bank.
    p = Part()
    for i in range(3):
        h = 0.255 * (3 - i)
        p.cube((0, 197.317 + i * 0.96, 4.56 + h * 0.5), (39.74, 0.96, h), stone)
        # Roll the lip down the riser without changing the standing strip.
        p.profile([
            [(x, 197.745 + i * 0.96 + y, 4.56 + h + z) for y, z in (
                (-0.043, -0.0025), (0.043, -0.0025), (0.043, 0.003),
                (0.039, 0.0105), (-0.039, 0.0105), (-0.043, 0.006),
            )]
            for x in (-19.87, 19.87)
        ], step)
    p.finish(arena, "Grandstand • raked seating platform", (-26, 0, 0))


def reflector(p, x, y, z):
    """Tapered cast bowl with a spun lip, prismatic lens and rear cooling fins."""
    direction = Vector((0, 0.64, -0.29)).normalized()
    down = direction.cross(Vector((1, 0, 0)))
    base = Vector((x, y, z))

    def point(u, v, t):
        return base + Vector((u, 0, 0)) + down * v + direction * t

    n = 12

    def ring(r, t):
        return [point(r * cos(i * pi / 6), r * sin(i * pi / 6), t) for i in range(n)]

    side = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    rear, rim, lip = ring(0.179, 0.019), ring(0.28, 0.414), ring(0.241, 0.455)
    p.add(rear + rim, side + [tuple(reversed(range(n)))], lead, range(n))
    p.add(rim + lip, side, silver, range(n))
    p.add(lip, [tuple(range(n))], flood)
    # The hollow hood shares its rim with the lens. No hidden lens end discs.
    p.add(ring(0.084, 0.455) + ring(0.065, 0.482), side + [tuple(range(n, 2 * n))], rail, range(n))
    for u in (-0.092, 0, 0.092):
        p.profile([
            [point(u + du, v, t) for t, v in ((-0.061, -0.098), (0.019, -0.152),
                                               (0.019, 0.152), (-0.061, 0.098))]
            for du in (0.009, -0.009)
        ], steel)


def access_ladder(p):
    """Raised first rung keeps the service ladder out of the public approach."""
    for x in (-0.209, 0.209):
        p.cube((x, -0.406, 10.83), (0.04, 0.055, 15.34), lead)
    for i in range(48):
        p.cube((0, -0.406, 3.31 + i * 0.32), (0.378, 0.033, 0.032), silver)
    for h in (3.36, 8.59, 14.39, 18.42):
        p.cube((0, -0.251, h), (0.077, 0.395, 0.098), steel)
        p.cube((0, -0.448, h), (0.509, 0.037, 0.105), lead)
        for x in (-0.209, 0.209):
            p.rod((x, -0.443, h), (x, -0.479, h), 0.028, silver, 6)


def masts():
    p = Part()
    p.pole(0, 0, 0, 0.56, 0.54, rock, 12)
    p.pole(0, 0, 0.55, 18.7, 0.25, steel, 10, 0.123)
    for z in [0.56, 1.2, 8.5, 14.3, 18.6]:
        p.pole(0, 0, z, z + 0.18, 0.32 - z * 0.008, silver, 12)
    p.cube((0, 0, 18.53), (4, 0.16, 0.25), lead)
    for x in (-1.7, 0, 1.7):
        p.rod((0, 0, 17.43), (x, 0, 18.51), 0.057, steel)
        p.beam((x, 0, 18.65), (x, 0.87, 20.66), 0.084, 0.082, lead)
    for j in range(3):
        y = 0.29 * j
        z = 18.96 + 0.64 * j
        p.cube((0, y, z), (4.48, 0.14, 0.13), silver)
        for i in range(7):
            reflector(p, 0.66 * (i - 3), y, z)
    access_ladder(p)
    positions = [((x, 398, 0), pi) for x in (-124, -62, 0, 62, 124)]
    positions.extend([((x, 217, 0), 0) for x in (-124, -90, 90, 124)])
    for side in [-1, 1]:
        for angle in [-0.71, 0, 0.71]:
            positions.append(((side * (H + 90.2 * cos(angle)), CY + 90.2 * sin(angle), 0), side * (pi / 2 + angle)))
    row(p, towers, "Floodlights • 3 by 7 reflectors", positions)
    # Each bank of reflectors lights a patch of the training oval. Aim the
    # luminaires inward, down from the mast crosspieces above both straights.
    beams = [(x, y, angle, 19.4, 4650) for (x, y, _), angle in positions]
    deck_masts = Part()
    for x in (-43, -13, 17, 47):
        y, foot = (207.9, 10.18) if x < 0 else (208.8, 3.19)
        deck_masts.pole(x, y, foot, foot + 0.21, 0.24, lead, 12)
        deck_masts.pole(x, y, foot, 14.72, 0.135, steel, 12, 0.085)
        deck_masts.cube((x, y, 14.7), (4.54, 0.17, 0.66), lead)
        for j in range(-3, 4):
            deck_masts.rod((x + j * 0.63, y + 0.07, 14.75), (x + j * 0.63, y + 0.32, 14.63), 0.255, steel, 12)
            deck_masts.rod((x + j * 0.63, y + 0.32, 14.63), (x + j * 0.63, y + 0.35, 14.615), 0.22, flood, 12)
        beams.append((x, y, 0, 14.7, 5200))
    deck_masts.finish(towers, "Grandstand • lighting banks")
    for x, y, a, z, watts in beams:
        inward = Vector((-sin(a), cos(a), 0))
        bank = make_light(
            "Training lights",
            towers,
            Vector((x, y, z)) + inward * 1.15,
            0,
            watts,
            (0.804, 0.91, 1),
            4.55,
            "AREA",
        )
        bank.data.shape = "RECTANGLE"
        bank.data.size_y = 1.76
        bank.rotation_euler = (inward * 31 - Vector((0, 0, z))).to_track_quat("-Z", "Y").to_euler()
    p = Part()
    for x in (-1.12, 1.12):
        for y in (-1.12, 1.12):
            p.cube((x, y, 9.36), (0.13, 0.13, 18.72), silver)
            p.cube((x, y, 0.32), (0.54, 0.54, 0.64), rock)
            for j in range(8):
                z = 0.24 + 2.28 * j
                if y * x > 0:
                    p.rod((x, y, z), (-x, y, z + 2.28), 0.041, steel)
                    p.rod((x, y, z), (x, -y, z + 2.28), 0.041, steel)
                if x > 0:
                    p.cube((0, y, z), (2.28, 0.125, 0.109), steel)
                if y > 0:
                    p.cube((x, 0, z), (0.125, 2.28, 0.109), steel)
    for z in range(56):
        p.cube((0.82, 0, z * 0.33 + 0.12), (0.048, 0.67, 0.031), silver)
    for y in [-0.34, 0.34]:
        p.cube((0.82, y, 9.46), (0.055, 0.055, 18.9), silver)
    # The ladder continues through a framed hole under each operator's hatch.
    for x, w in [(-0.7675, 2.395), (1.5525, 0.825)]:
        p.cube((x, 0, 18.72), (w, 3.7, 0.25), stone)
    for sign in (-1, 1):
        p.cube((0.785, 1.164 * sign, 18.72), (0.71, 1.372, 0.25), stone)
        for x, y, w, d in [(sign * 1.615, 0, 0.19, 3.06), (0, sign * 1.45, 3.08, 0.16)]:
            p.cube((x, y, 19.38), (w, d, 1.13), brick)
            p.cube((x, y, 19.923), (w + 0.035, d + 0.035, 0.072), cream)
            p.cube((x, y, 20.51), (w * 0.033 if d > w else w, d * 0.033 if w > d else d, 1.15), glass)
    for y in (-1.5, 1.5):
        for x in (-1.68, -0.56, 0.56, 1.68):
            p.cube((x, y, 20.47), (0.082, 0.082, 1.23), lead)
    p.cube((0, 0, 21.17), (3.91, 3.75, 0.26), rail)
    p.pole(-1, 1, 21.2, 22.74, 0.028, lead)
    row(
        p,
        towers,
        "Judges’ lookout • lattice tower",
        [((x, y, 0), 0) for x, y in [(-149, 394), (149, 394), (-32, 398), (32, 398), (-149, 219), (149, 219)]],
    )
