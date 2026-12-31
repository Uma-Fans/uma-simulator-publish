"""Cypress pavilion and tea setting."""

from itertools import pairwise
from math import cos, pi, sin, sqrt

from craft import Mesh, bronze, bulb, gold, iron, lamp, oak, teak
from garden_walks.site import (
    W,
    Y,
    basalt,
    celadon,
    cypress,
    house,
    jasper,
    moss,
    pine,
    put,
    slate,
    straw,
)
from joinery import Form, arc_rect
from mathutils import Vector


def tea(g):
    g.box(jasper, 0, 0, 0.022, 0.66, 0.48, 0.045)
    for i in (-1, 1):
        g.box(teak, i * 0.324, 0, 0.053, 0.016, 0.49, 0.035)
        g.box(teak, 0, i * 0.236, 0.053, 0.649, 0.017, 0.035)
    for x, y in [(-0.181, 0.109), (0.138, 0.141), (0.214, -0.112)]:
        g.turn(oak, x, y, [(0.04, 0.065), (0.058, 0.063)], 24)
        g.turn(
            celadon,
            x,
            y,
            [
                (0.058, 0.027),
                (0.063, 0.021),
                (0.071, 0.038),
                (0.102, 0.048),
                (0.126, 0.047),
                (0.126, 0.043),
                (0.105, 0.042),
            ],
            24,
        )
        g.turn(moss, x, y, [(0.101, 0.043), (0.116, 0.044)], 24)
    x, y = -0.053, -0.062
    g.turn(celadon, x, y, [(0.038, 0.051), (0.059, 0.09), (0.137, 0.105), (0.176, 0.073), (0.184, 0.06)], 24)
    g.turn(celadon, x, y, [(0.181, 0.079), (0.19, 0.078), (0.204, 0.031), (0.222, 0.014), (0.232, 0.025)], 24)
    g.rod(celadon, (x - 0.081, y, 0.104), (x - 0.183, y, 0.183), 0.034, 12, 0.021)
    g.rod(iron, (x - 0.181, y, 0.182), (x - 0.185, y, 0.185), 0.016, 12)
    # Wound reed grip, eyelets and two inlaid celadon lines.
    for t in (-1, 1):
        g.rod(bronze, (x + t * 0.089, y, 0.13), (x + t * 0.112, y, 0.13), 0.012, 10)
        g.ell(bronze, x + t * 0.109, y, 0.133, 0.014, 0.018, 0.021, 10)
    for i in range(-11, 12):
        a = pi / 2 + i * 0.034
        p, q = [(x + 0.108 * cos(a + j * 0.013), y, 0.132 + 0.18 * sin(a + j * 0.013)) for j in [-1, 1]]
        g.rod(straw if i % 4 else bronze, p, q, 0.011, 8)
    for z0 in [0.181, 0.187]:
        g.turn(pine, x, y, [(z0, 0.0795), (z0 + 0.0019, 0.0795)], 32)
    g.arch(cypress, x, y, 0.132, 0.102, 0.174, 0.012, 0.013, 20)


def shelter():
    g = Form()
    for s in (-1, 1):
        for x in (-3.6, -1.8, 1.8, 3.6):
            y = s * 1.68
            g.frustum(basalt, x, y, 0.02, 0.316, 0.356, 0.356, 0.292, 0.292)
            g.box(teak, x, y, 1.696, 0.18, 0.18, 2.79)
            # Plinth to sill and beam to bracket are continuous. The lower
            # flange of a cast shoe is exposed just above the floorboards.
            g.rounded(bronze, x, y, 0.55, 0.203, 0.203, 0.1, 0.011, 0.004, 2)
            g.rounded(bronze, x, y, 0.526, 0.235, 0.235, 0.028, 0.016, 0.006, 2)
            for z, w, base in [(2.782, 0.241, 0.213), (2.929, 0.429, 0.241), (3.076, 0.601, 0.429)]:
                g.frustum(cypress, x, y, z - 0.074, z + 0.032, base, base, w, w)
                g.box(cypress, x, y, z + 0.052, w, w, 0.044)
        g.box(teak, 0, s * 1.68, 3.139, 8.151, 0.222, 0.213)
        for i in range(29):
            # Planed rafter toes tuck under the curved fascia. The bevel
            # broadens towards the drip edge and closes against a dark cap.
            x = (i - 14) * 0.27
            g.skin(cypress, [
                [(x + dx, s * y, 3.258 - s * dz) for dx, dz in arc_rect(w, h, 0.016, 1)]
                for y, w, h in ((0, 0.113, 0.109), (2.279, 0.113, 0.109), (2.427, 0.097, 0.083))
            ], smooth=False)
            g.box(teak, x, s * 2.443, 3.258, 0.106, 0.036, 0.091)
        g.box(teak, s * 3.6, 0, 3.065, 0.204, 4.72, 0.237)
        for side in (-1, 1):
            for h in (0.823, 1.138):
                g.box(teak, s * 3.6, side * 1.512, h, 0.084, 0.362, 0.092)
            g.box(oak, s * 3.6, side * 1.387, 0.833, 0.079, 0.088, 0.721)
        # Lattice shutters gathered at the far corners.
        g.box(straw, s * 2.696, 1.71, 1.581, 1.57, 0.051, 2.197)
        for j in range(8):
            g.box(cypress, s * 2.696 + (j - 3.5) * 0.205, 1.66, 1.581, 0.031, 0.039, 2.225)
        for j in range(11):
            g.box(cypress, s * 2.696, 1.66, 1.581 + (j - 5) * 0.205, 1.573, 0.039, 0.031)
        for j in range(3):
            top = 0.513 - (j + 1) * (0.513 - 0.055) / 4
            g.box(oak, s * (3.812 + j * 0.308), 0, top - 0.071, 0.309, 2.5, 0.142)
    g.box(teak, 0, 0, 0.348, 7.467, 3.969, 0.244)
    for i in range(23):
        g.box(cypress, 0, (i - 11) * 0.172, 0.486, 7.473, 0.168, 0.054)
    for i in [-1, 0, 1]:
        for s in (-1, 1):
            g.box(straw, 1.949 * i, 0.46 * s, 0.536, 1.944, 0.909, 0.046)
            for edge in (-1, 1):
                g.box(pine, 1.949 * i, 0.46 * s + edge * 0.426, 0.562, 1.946, 0.047, 0.011)
    g.box(teak, 0, 1.72, 1.008, 3.57, 0.126, 0.126)
    for x in [-1.2, -0.6, 0, 0.6, 1.2]:
        g.box(cypress, x, 1.72, 0.769, 0.054, 0.07, 0.574)
    g.box(teak, 0, 0, 3.148, 8.11, 0.194, 0.189)
    hall = g.finish("Cypress shelter   /   platform, lattice and mats", house, (W, Y + 9.5, 0), bevel=0.005)
    hall.modifiers[0].segments = 1
    # The hips rise towards the corners and are capped with a heavier barrel tile.
    g = Form()

    def point(x, y, t):
        return Vector(
            (
                (4.384 - 2.4 * t) * x,
                2.54 * (1 - t) * y,
                3.347 + 1.399 * t**1.42 + 0.259 * (abs(x * y) ** 4) * (1 - t) ** 3,
            )
        )

    for s in (-1, 1):
        for k in range(2):

            def surface(a, t, k=k, s=s):
                return point(a, s, t) if k == 0 else point(s, a, t)

            n = 52 if k == 0 else 29
            for i in range(n + 1):
                a = i * 2 / n - 1
                pts = [surface(a, t / 9) for t in range(10)]
                for j, (p, q) in enumerate(pairwise(pts)):
                    if i < n:
                        b = (i + 1) * 2 / n - 1
                        verts = [p, surface(b, j / 9), surface(b, (j + 1) / 9), q]
                        if k == 1 and j == 8:
                            verts = verts[:3]
                        if (k == 0) == (s > 0):
                            verts.reverse()
                        g.add(slate, verts, [tuple(range(len(verts)))])
                # Adjacent faces share a single hip. Sweep each tile from eave
                # to ridge without plugging every subdivision with an end cap.
                if k == 0 or 0 < i < n:
                    g.pipe(slate, pts, 0.082 if i in (0, n) else 0.037, 8)
                if i < n:
                    q = surface((i + 1) * 2 / n - 1, 0)
                    g.rod(teak, pts[0] - Vector((0, 0, 0.108)), q - Vector((0, 0, 0.108)), 0.096, 8)
                    g.rod(slate, pts[0], q, 0.082, 8)
            for j in range(1, 9):
                g.pipe(slate, [surface(i / 12 - 1, j / 9) for i in range(25)], 0.026, 6)
        x = 2.024 * s
        g.turn(slate, x, 0, [(4.686, 0.143), (4.829, 0.143), (4.975, 0.042)], 10)
        g.ell(gold, x, 0, 4.991, 0.066, 0.066, 0.061, 10)
    g.rod(slate, (-2.04, 0, 4.754), (2.04, 0, 4.754), 0.134, 14)
    g.finish("Cypress shelter   /   curved tiled hips and ridge caps", house, (W, Y + 9.5, 0))
    for i, x in enumerate((-1.982, 0, 1.982)):
        y = Y + 9.5
        g = Mesh()
        g.box(teak, 0, 0, 0.21, 1.017, 0.55, 0.042)
        g.box(jasper, 0, 0, 0.241, 1.074, 0.578, 0.035)
        for s in (-1, 1):
            g.box(teak, s * 0.421, 0, 0.095, 0.082, 0.475, 0.19)
            g.box(jasper, s * 0.784, 0, 0.05, 0.399, 0.473, 0.102)
            for edge in (-1, 1):
                g.box(pine, s * 0.784, edge * 0.216, 0.109, 0.358, 0.013, 0.006)
            g.box(straw, s * 0.784, 0, 0.102, 0.366, 0.448, 0.016)
        g.finish("Low lacquer table   /   seat mats", house, (W + x, y, 0.56), bevel=0.012)
        put(house, "tea", "Celadon tea service", (W + x, y, 0.819), tea, 0.088 * i - 0.089)
    lamp("Pavilion   /   canopy bounce", house, (W, Y + 9.45, 2.875), 92, 136, (1, 0.835, 0.569), 1.2, "AREA")
    for x in [-2.698, 2.698]:
        g = Form()
        g.box(iron, 0, 0.031, 3.099, 0.071, 0.127, 0.042)
        g.turn(iron, 0, 0, [(2.68, 0.022), (2.772, 0.012), (3.048, 0.012), (3.099, 0.035)], 10, flat_caps=True)
        g.turn(teak, 0, 0, [(2.667, 0.097), (2.681, 0.106), (2.716, 0.071), (2.727, 0.043)], 16, flat_caps=True)
        g.ell(bulb, 0, 0, 2.449, 0.182, 0.182, 0.257, 20)
        for j in range(-8, 9):
            # Thin open hoops sit on the paper, avoiding two hidden
            # collision discs through the shade at every rib.
            edges = []
            for dz in (-0.002, 0.002):
                h = j * 0.028 + dz
                r = 0.186 * sqrt(1 - (h / 0.258) ** 2)
                edges.append([(r * cos(i * pi / 10), r * sin(i * pi / 10), 2.449 + h) for i in range(20)])
            g.skin(jasper if abs(j) == 8 else cypress, edges, caps=False)
        g.turn(teak, 0, 0, [(2.157, 0.048), (2.166, 0.083), (2.212, 0.096), (2.224, 0.092)], 16, flat_caps=True)
        g.turn(gold, 0, 0, [(2.137, 0.021), (2.148, 0.036), (2.164, 0.032)], 12, flat_caps=True)
        g.finish("Ribbed paper lantern", house, (W + x, Y + 7.68, 0))
        lamp("Evening lantern", house, (W + x, Y + 7.46, 2.21), 0, 61, (1, 0.62, 0.32), 0.32)
