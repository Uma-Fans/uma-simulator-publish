"""Indoor arena, marked court, baskets and circulation."""

import math
from math import cos, pi, sin, tau

from sports.architecture import arch_panel, drape, emblem, masonry, window
from sports.site import (
    Part,
    balustrade,
    black,
    brass,
    brick,
    concrete,
    court,
    cream,
    glass,
    gold,
    iron,
    lead,
    light,
    luminaire,
    mat,
    oak,
    rail,
    red,
    rock,
    roof,
    row,
    signage,
    silver,
    steel,
    steps,
    stone,
    wood,
)


def floor_ring(p, x, y, z, r, w, a0, a1, m, n=64):
    pts = [
        (x + d * cos(a0 + (a1 - a0) * i / n), y + d * sin(a0 + (a1 - a0) * i / n), z)
        for i in range(n + 1)
        for d in (r - w * 0.5, r + w * 0.5)
    ]
    p.add(pts, [(i, i + 1, i + 3, i + 2) for i in range(0, n * 2, 2)], m)


def basket(p, x, y, sign, court_y):
    p.cube((x, y, 3.51), (0.096, 1.85, 1.18), lead)
    p.cube((x + 0.052 * sign, y, 3.51), (0.03, 1.76, 1.09), rail)
    for edge in (-1, 1):
        p.cube((x + 0.048 * sign, y + edge * 0.9, 3.51), (0.033, 0.045, 1.086), steel)
        p.cube((x + 0.048 * sign, y, 3.51 + edge * 0.567), (0.034, 1.84, 0.044), steel)
        # Butt the two uprights into the horizontal target strips.
        p.cube((x + 0.074 * sign, y + edge * 0.31, 3.315), (0.02, 0.04, 0.405), black)
        for z in (3.012, 4.008):
            p.rod((x + 0.061 * sign, y + edge * 0.9, z), (x + 0.073 * sign, y + edge * 0.9, z), 0.014, lead)

    for h in (3.09, 3.54):
        p.cube((x + 0.074 * sign, y, h), (0.02, 0.66, 0.045), black)
    p.cube((x + 0.17 * sign, y, 3.05), (0.25, 0.162, 0.027), red)
    center = x + 0.47 * sign

    # One bent hoop with a continuous normal across the final weld.
    def rim(j, r, z):
        return (center + r * cos(tau * j / 40), y + r * sin(tau * j / 40), z)

    p.add(
        [
            rim(i, 0.23 + 0.014 * cos(a * tau / 6), 3.068 + 0.014 * sin(a * tau / 6))
            for i in range(40)
            for a in range(6)
        ],
        [
            (i + j, (i + j + 6) % 240, (i + (j + 1) % 6 + 6) % 240, i + (j + 1) % 6)
            for i in range(0, 240, 6)
            for j in range(6)
        ],
        red,
        range(240),
    )
    for i in range(0, 40, 2):
        for s in (-1, 1):
            p.rod(rim(i, 0.225, 3.055), rim(i + 6 * s, 0.141, 2.636), 0.0039, rail, 4)
    for side in (-1, 1):
        # The old braces ended in air behind the balustrade. Socket both
        # clevises into the gallery beam, on the court side of the rail.
        dy = y + side * 0.68
        foot = x - 0.211 * sign
        # The south landing has a 26 mm shallower fascia.
        underside = 3.52 if court_y + dy < -10.5 else 3.494
        for z, hinge, base in ((3.94, 4.038, 3.744), (3.09, 3.238, underside)):
            p.cube((x - 0.051 * sign, dy, z), (0.036, 0.138, 0.18), lead)
            p.beam((x - 0.063 * sign, dy, z), (foot, dy, hinge), 0.053, 0.056, steel)
            up = 1 if hinge > base else -1
            p.beam((foot, dy, hinge), (foot, dy, base + 0.018 * up), 0.079, 0.072, lead)
            p.rod((foot, dy - 0.052, hinge), (foot, dy + 0.052, hinge), 0.047, steel, 12)
            p.rod((foot, dy - 0.061, hinge), (foot, dy + 0.061, hinge), 0.021, black, 6)
            p.cube((foot, dy, base + 0.012 * up), (0.118, 0.179, 0.024), steel)


def gymnasium():
    velvet = mat("Stage velvet", "802832", 0.9, shade="ac3f42", scale=3)
    indigo = mat("Velours", "62667a", 0.84)
    maple = masonry(
        "Arena • maple planks",
        "c78741",
        "f0bd72",
        "a56e40",
        (1.97, 0.134),
        0.0017,
        0.48,
        0.28,
        0.00057,
        0.04,
    )
    room = (107, 57, 0)
    p = Part()
    p.cube((0, 0, 0.017), (34, 42, 0.064), maple)
    for side in (-1, 1):
        # Ground-level locker doors, retractable bleachers, guard rail.
        p.cube((side * 16.98, 0, 2.85), (0.44, 42, 5.7), brick)
        p.cube((side * 16.98, 0, 0.46), (0.59, 42, 0.9), rock)
        p.cube((side * 16.98, 0, 3.64), (0.64, 42, 0.315), cream)
        for j in range(8):
            y = -18.375 + 5.25 * j
            if j % 2:
                for t in (-1, 1):
                    p.cube((side * 13.066, y + t * 1.861, 1.77), (0.14, 1.504, 3.445), oak)
                p.cube((side * 13.066, y, 2.89), (0.14, 2.26, 1.208), oak)
            else:
                p.cube((side * 13.066, y, 1.77), (0.14, 5.25, 3.445), oak)
            if j >= 2:
                p.cube((side * 14.906, y, 3.425), (3.599, 5.25, 0.211), cream)
            if not j % 2 and j:
                p.cube((side * 14.927, y - 2.61, 1.716), (3.66, 0.137, 3.38), cream)
            for k in range(7):
                height = 0.24 + 0.46 * k
                if j % 2 and height < 2.298:
                    for t in (-1, 1):
                        p.cube((side * 12.986, y + t * 1.877, height), (0.029, 1.421, 0.014), wood)
                else:
                    p.cube((side * 12.986, y, height), (0.029, 5.21, 0.014), wood)
            if j % 2:
                for t in (-1, 1):
                    p.cube((side * 12.966, y + t * 1.877, 0.187), (0.059, 1.42, 0.263), wood)
                    p.cube((side * 13.022, y + t * 1.106, 1.179), (0.359, 0.134, 2.26), brass)
                    p.cube((side * 12.922, y + t * 1.623, 1.136), (0.061, 1.036, 2.18), rock)
                    p.cube((side * 12.872, y + t * 1.242, 1.046), (0.078, 0.05, 0.244), silver)
                p.cube((side * 13.022, y, 2.344), (0.359, 2.34, 0.129), brass)
            else:
                p.cube((side * 12.909, y, 1.71), (0.11, 3.563, 1.19), stone)
                p.cube((side * 12.837, y, 1.71), (0.038, 3.43, 1.08), lead)
                for k in range(5):
                    p.cube((side * 12.798, y, 1.23 + k * 0.222), (0.053, 3.42, 0.034), steel)
                for off in (-0.85, 0, 0.85):
                    p.cube((side * 12.802, y + off, 1.72), (0.041, 0.06, 1.066), silver)
            p.cube((side * 12.943, y + 2.625, 1.74), (0.31, 0.36, 3.4), cream)
            for k in range(5 if j >= 2 else 0):
                x = side * (13.45 + k * 0.647)
                z = 3.56 + k * 0.333
                p.cube((x, y, z), (0.647, 5.242, 0.373), stone)
                for i in range(1, 9):
                    p.cube(
                        (x - side * 0.09, y + (i - 4) * 0.53, z + 0.225),
                        (0.459, 0.501, 0.083),
                        velvet if j % 2 else rail,
                    )
                    p.cube(
                        (x + side * 0.129, y + (i - 4) * 0.53, z + 0.365),
                        (0.06, 0.501, 0.31),
                        velvet if j % 2 else rail,
                    )
            p.cube((side * 16.96, y + 2.63, 5.79), (0.87, 0.58, 11.59), cream)
        p.cube((side * 12.65, 5.25, 3.619), (1.085, 31.5, 0.25), wood)
        p.cube((side * 12.56, -16.358, 3.518), (0.44, 9.28, 0.253), wood)
        p.cube((side * 13.539, -11.11, 3.632), (2.907, 1.22, 0.224), wood)
        balustrade(p, (side * 13.175, -11.73), (side * 14.953, -11.73), 2, 3.744)
        balustrade(p, (side * 14.986, -14.84), (side * 14.986, -11.727), 3, 3.744)
        balustrade(p, (side * 13.197, -14.832), (side * 13.197, -11.737), 3, 3.45)
        p.cube((side * 13.047, -16.358, 3.516), (0.553, 9.28, 0.254), wood)
        balustrade(p, (side * 12.396, -20.92), (side * 12.396, 20.92), 24, 3.645, 1.008)
        p.cube((side * 16.88, 0, 11.496), (1.15, 43.8, 0.49), cream)
        p.cube((side * 16.88, 0, 11.844), (1.39, 44.12, 0.26), brass)
        p.cube((side * 16.88, 0, 5.671), (0.85, 42, 0.276), cream)
        # Gallery stair occupies the first two bays. The high landing turns onto
        # a 1.45 m clear passage to the longitudinal aisle.
        steps(p, (side * 14.087, -14.84), 1.777, -0.233, 0.168, 22, 0.049)
        p.cube((side * 14.945, -20.465, 3.644), (3.65, 1.064, 0.204), stone)
        p.cube((side * 15.851, -15.235, 3.643), (1.747, 9.468, 0.201), stone)
        for edge in (13.245, 14.947):
            p.rod((side * edge, -14.934, 1.233), (side * edge, -19.92, 4.844), 0.033, silver)
            for i in range(7):
                p.pole(side * edge, -14.937 - i * 0.832, 0.204 + i * 0.58, 1.233 + i * 0.602, 0.024, lead)
    # Front vestibule, central double door held open onto the entry plaza.
    for side in (-1, 1):
        p.cube((side * 9.5, -21, 2.76), (15, 0.45, 5.52), brick)
        p.cube((side * 9.51, -21, 0.42), (15, 0.59, 0.84), stone)
        p.cube((side * 2.04, -21, 1.76), (0.34, 0.62, 3.52), cream)
        p.cube((side * 2.03, -20.08, 1.524), (0.125, 1.857, 0.132), brass)
        p.cube((side * 2.03, -20.08, 1.48), (0.059, 1.78, 2.73), glass)
        for height in (0.128, 2.902):
            p.cube((side * 2.03, -20.08, height), (0.15, 1.88, 0.17), lead)
        for y in (-20.99, -19.19):
            p.cube((side * 2.03, y, 1.52), (0.13, 0.095, 2.84), lead)
        p.cube((side * 1.89, -19.44, 1.19), (0.052, 0.058, 0.62), brass)
        for x in (4.12, 8.64, 13.16, 16.74):
            p.cube((side * x, -21, 2.85), (0.61, 0.75, 5.7), cream)
    p.cube((0, -21, 4.234), (4, 0.45, 2.546), brick)
    p.cube((0, -21, 5.648), (34.88, 0.726, 0.263), cream)
    p.cube((0, -22.4, 3.23), (11.5, 3.57, 0.31), roof)
    p.cube((0, -24.15, 3.21), (11.75, 0.183, 0.36), cream)
    p.cube((0, -21.28, 4.43), (7.3, 0.17, 0.823), lead)
    for x in (-5.29, 5.29):
        p.pole(x, -23.62, 0, 3.07, 0.19, cream, 16)
        p.pole(x, -23.62, 0, 0.31, 0.29, stone, 16)
    p.cube((0, -23.52, 0.021), (14, 5.68, 0.044), concrete)
    signage(
        court,
        "Gymnasium • fascia",
        "T R A C E N     /     S P O R T S   H A L L",
        (107, 35.582, 4.43),
        0.328,
        0,
        cream,
    )
    p.finish(court, "Gymnasium • locker runs, spectator gallery & entry", room)

    p = Part()
    window(p, 5.25, 11.69, 6.073, 9.53, 11.13, margin=1.088, base=5.7, wall=cream, trim=brass, frame=lead)
    for side in (-1, 1):
        drape(p, side * 1.726 - 0.392, side * 1.726 + 0.392, 0.38, 5.35, 11.171, 0.13, indigo, 5, 0.65)
        p.cube((side * 1.726, 0.421, 7.479), (0.336, 0.265, 0.084), gold)
    row(
        p,
        court,
        "Gallery • arched lights & tied drapes",
        [((107 + 17 * side, 38.625 + j * 5.25, 0), side * pi / 2) for side in (-1, 1) for j in range(8)],
    )
    p = Part()
    for side in (-1, 1):
        th = math.atan(3.51 / 17.7) * side
        p.cube((side * 8.85, 0, 13.67), (18.044, 44.07, 0.305), roof, (0, th, 0))
        p.cube((side * 8.85, 0, 13.473), (18.02, 43.91, 0.132), cream, (0, th, 0))
        for j in range(46):
            p.cube((side * 8.85, j * 0.96 - 21.6, 13.853), (18.04, 0.065, 0.052), roof, (0, th, 0))
        for y in (-21, 21):
            p.cube((side * 8.85, y + math.copysign(0.81, y), 13.58), (18.036, 0.354, 0.556), cream, (0, th, 0))
        for j in range(9):
            y = -21 + j * 5.25
            p.cube((side * 8.4, y, 13.112), (17.142, 0.307, 0.67), oak, (0, th, 0))
            p.cube((side * 8.4, y, 12.793), (17.142, 0.387, 0.095), brass, (0, th, 0))
            for off in [2.6, 7.44, 12.27]:
                h = 14.261 - off * 0.198
                p.pole(side * off, y, h - 0.144, h + 0.22, 0.173, lead)
                for a, b in ((-0.251, 0), (0.251, 0), (0, -0.251), (0, 0.251)):
                    p.pole(side * off + a, y + b, h - 0.37, h - 0.109, 0.188, stone, 12, 0.079)
                    p.pole(side * off + a, y + b, h - 0.389, h - 0.35, 0.165, light, 16)
    p.cube((0, 0, 15.614), (0.55, 44.24, 0.133), roof)
    for end in (-1, 1):
        for side in (-1, 1):
            p.cube((side * 13.61, end * 21, 8.641), (6.78, 0.43, 5.739), brick)
            p.cube((side * 10.22, end * 21, 9.572), (0.51, 0.59, 7.6), cream)
            arch_panel(
                p,
                end * 21,
                0.463,
                *sorted((side * 0.001, side * 17.2)),
                lambda x: 11.496,
                lambda x: 15.336 - 0.198 * abs(x),
                brick,
            )
    p.finish(court, "Gymnasium • zinc gable, laminated beams & high bays", room)
    p = Part()
    window(
        p,
        4.09,
        11.5,
        7.642,
        10.089,
        11.18,
        margin=0.23,
        base=5.78,
        wall=cream,
        trim=brass,
        frame=lead,
        columns=3,
        rows=2,
    )
    row(
        p,
        court,
        "Gable • five fanlights",
        [((107 + i * 4.09, y, 0), 0) for y in (36, 78) for i in range(-2, 3)],
    )
    p = Part()
    p.cube((0, 20.96, 2.912), (34, 0.45, 5.823), brick)
    p.cube((0, 18.631, 0.518), (21.73, 4.89, 0.943), oak)
    for j in range(15):
        p.cube(((j - 7) * 1.425, 16.179, 0.52), (1.344, 0.097, 0.686), cream)
    p.cube((0, 16.163, 0.996), (21.72, 0.174, 0.112), brass)
    p.cube((0, 16.462, 6.277), (26, 0.688, 2.26), oak)
    p.cube((0, 16.075, 6.06), (21.55, 0.105, 0.262), velvet)
    p.cube((0, 15.997, 5.942), (21.68, 0.11, 0.081), gold)
    p.cube((0, 16.523, 7.451), (26, 0.798, 0.179), brass)
    p.cube((0, 18.652, 7.78), (26, 4.45, 0.155), cream)
    for side in (-1, 1):
        p.cube((side * 11.743, 16.406, 2.716), (2.79, 0.61, 5.367), oak)
        p.cube((side * 11.54, 16.052, 2.64), (1.69, 0.115, 4.23), wood)
        p.cube((side * 11.54, 15.976, 1.32), (0.088, 0.07, 0.37), brass)
        p.cube((side * 11.54, 15.879, 5.833), (0.64, 0.44, 1.134), lead)
        for z in (5.536, 5.836, 6.142):
            p.rod((side * 11.54, 15.62, z), (side * 11.54, 15.657, z), 0.125, black, 16)
        drape(p, side * 8.61 - 1.74, side * 8.61 + 1.74, 16.778, 1.03, 5.28, 0.099, velvet, 12)
        steps(p, (side * 9.45, 14.565), 1.45, 0.32, 0.189, 5, 0.05)
    drape(p, -10.36, 10.36, 20.27, 1.031, 6.1, 0.154, cream, 54)
    drape(p, -10.36, 10.36, 16.93, 4.91, 5.33, 0.098, velvet, 60)
    p.rod((0, 15.916, 6.732), (0, 16.113, 6.732), 0.557, brass, 32)
    p.rod((0, 15.902, 6.732), (0, 15.93, 6.732), 0.483, iron, 32)
    emblem(p, (0, 15.85, 6.727), 0.319)
    p.finish(court, "Gymnasium • proscenium, curtains & speakers", room)
    for y in (-10.18, 6.63):
        p = Part()
        for dy in (-7.5, 7.5):
            p.cube((0, dy, 0.051), (22.65, 0.068, 0.003), rail)
        for dx in (-11.29, 0, 11.29):
            p.cube((dx, 0, 0.052), (0.065, 14.94, 0.003), rail)
        floor_ring(p, 0, 0, 0.054, 1.81, 0.061, 0, tau, rail)
        for side in (-1, 1):
            for dy in (-2.42, 2.42):
                p.cube((8.705 * side, dy, 0.053), (5.134, 0.061, 0.003), rail)
            p.cube((6.133 * side, 0, 0.053), (0.064, 4.86, 0.003), rail)
            floor_ring(p, 6.133 * side, 0, 0.056, 1.8, 0.055, 0, tau, rail)
            a = pi / 2 if side == 1 else -pi / 2
            floor_ring(p, 10.8 * side, 0, 0.057, 6.63, 0.06, a, a + pi, rail)
            basket(p, side * 12.06, 0, -side, y)
        p.finish(court, "Basketball • backboards, nets & maple markings", (107, 57 + y, 0))
    for y in (41, 51, 61, 71):
        for x in (100, 114):
            luminaire(court, "Court bounce", (x, y, 11.58), 1170, 8)
    luminaire(court, "Stage footlight", (107, 75, 4.75), 650, 4)
