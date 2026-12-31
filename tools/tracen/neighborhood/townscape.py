"""The two ends of the avenue. Shopfronts, the bus stop and the public garden."""

from math import cos, pi, sin, tau

from craft import collection, gold, iron, ivory, oak, sill, teak, trim
from joinery import Form, maple
from mathutils import Vector
from neighborhood import street
from neighborhood.cafe import plaza
from neighborhood.shops import florist, shop_row, sidewalk_sign
from neighborhood.street import (
    arc_lamp,
    blue,
    bollard,
    copper,
    crosswalk,
    green,
    item,
    lacquer,
    pink,
    planter,
    road,
    stone,
    summer_maple,
    sun,
    tangerine,
    tree_grate,
    typeface,
    vine,
    walk,
)
from teaching.teaching_wall import _Letterpress

__all__ = ["crosswalk", "draw", "garden_seat", "gazebo", "item", "park_map", "playground", "road", "west_park"]


def garden_seat(g):
    for i in range(4):
        g.rounded(maple, 0, (i - 1.5) * 0.135, 0.472, 1.874, 0.12, 0.045, 0.015, 0.003, 2)
        g.box(maple, 0, 0.244 + i * 0.029, 0.576 + i * 0.109, 1.874, 0.041, 0.088)
    for x in (-0.766, 0.766):
        for y in (-0.19, 0.214):
            g.rounded(iron, x, y, 0.011, 0.146, 0.141, 0.022, 0.021, 0.003)
        for i in range(4):
            g.turn(gold, x, (i - 1.5) * 0.135, [(0.493, 0.008), (0.499, 0.009)], 7)
        g.pipe(iron, [(x, 0.34, 0.943), (x, 0.197, 0.426), (x, -0.19, 0.426), (x, -0.19, 0.014)], 0.031)
        g.rod(iron, (x, 0.197, 0.42), (x, 0.214, 0.014), 0.031, 9)


def gazebo(g):
    g.box(oak, 0, 0, 0.144, 6.041, 4.637, 0.289)
    g.box(maple, 0, -2.537, 0.076, 3.047, 0.493, 0.152)
    for x in (-2.73, 2.73):
        for y in (-2.024, 2.024):
            g.box(oak, x, y, 1.629, 0.194, 0.191, 3.258)
            g.box(sill, x, y, 0.673, 0.236, 0.236, 0.751)
            g.box(ivory, x, y, 1.092, 0.278, 0.276, 0.104)
            g.box(iron, x, y, 1.171, 0.214, 0.211, 0.068)
            g.frustum(oak, x, y, 2.905, 3.048, 0.202, 0.202, 0.377, 0.377)
            # Paired knee braces, wooden pegs and copper flashings on the hips.
            for dx, dy in ((-0.27 * x, 0), (0, -0.363 * y)):
                g.rod(teak, (x, y, 2.324), (x + dx, y + dy, 3.079), 0.107, 4)
                g.rod(copper, (x, y, 2.438), (x - dx * 0.163, y - dy * 0.163, 2.438), 0.031, 9)
            g.rod(copper, (1.257 * x, 1.294 * y, 3.348), (0.421 * x, 0.032 * y, 4.749), 0.056, 8)
            g.ell(copper, 1.257 * x, 1.294 * y, 3.348, 0.071, 0.071, 0.079, 7)
    for s in (-1, 1):
        g.box(teak, 0, s * 2.024, 3.041, 6.449, 0.173, 0.173)
        g.box(teak, s * 2.73, 0, 3.036, 0.169, 4.823, 0.164)
        for i in range(-6, 7):
            g.rod(copper, (i * 0.516, s * 2.614, 3.351), (i * 0.162, s * 0.06, 4.745), 0.018, 6)
        for i in range(-4, 5):
            g.rod(copper, (s * 3.423, i * 0.517, 3.35), (s * 1.15, i * 0.011, 4.747), 0.018, 6)
    g.box(teak, 0, 0, 3.259, 6.89, 5.244, 0.187)
    g.frustum(tangerine, 0, 0, 3.347, 4.746, 6.86, 5.239, 2.297, 0.13)
    g.rod(copper, (-1.323, 0, 4.749), (1.323, 0, 4.749), 0.091, 10)
    for i in range(12):
        g.box(teak, (i - 5.5) * 0.591, 0, 3.126, 0.107, 5.396, 0.137)


def playground(g):
    """Twisting chute beside a platform with ladder and double-height railings."""
    for x in (-0.915, 0.915):
        for y in (-0.953, 0.953):
            g.rod(tangerine, (x, y, 0), (x, y, 4.954), 0.112, 12)
    for z in (1.42, 3.041):
        g.rounded(sun, 0, 0, z, 2.218, 2.219, 0.165, 0.129, 0.056)
        # Opposed stairs and offset exits keep each landing clear.
        for side in (-1, 1):
            # The upper landing feeds the curved tube. The lower one feeds the open slide.
            for axis in (0, 1):
                if axis == 0:
                    opening = (side > 0) == (z > 2)
                else:
                    opening = (side < 0) == (z > 2)

                def rail(t, h, side=side, z=z, axis=axis):
                    return (t, side * 1.016, z + h) if axis == 0 else (side * 1.016, t, z + h)

                for a, b in [(-0.962, -0.554), (0.554, 0.962)] if opening else [(-0.962, 0.962)]:
                    bars = round((b - a) / 0.149)
                    g.rod(pink, rail(a, 0.959), rail(b, 0.959), 0.054, 10)
                    for i in range(bars + 1):
                        t = a + (b - a) * i / bars
                        g.rod(pink, rail(t, 0.021), rail(t, 0.966), 0.027, 8)
    g.turn(
        pink,
        0,
        0,
        [(4.694, 1.599), (4.947, 1.539), (5.371, 1.286), (5.661, 0.866), (5.823, 0.361), (5.854, 0.056)],
        32,
    )
    g.turn(sun, 0, 0, [(5.821, 0.083), (6.309, 0.083)], 12)
    g.ell(pink, 0, 0, 6.304, 0.139, 0.139, 0.139, 12)
    for side, total, count, step in ((1, 3.1235, 15, 0.179), (-1, 1.5025, 8, 0.252)):
        rise = total / (count + 1)
        tip = 1.109 + step * (count - 0.5)
        for i in range(count):
            y = side * (tip - step * i)
            z = (i + 1) * rise
            g.rounded(sun, 0, y, z - 0.042, 1.004, step + 0.001, 0.084, 0.017, 0.008, 2)
            for k in (-1, 0, 1):
                g.box(tangerine, 0, y + step * 0.21 * k, z + 0.001, 0.783, 0.011, 0.004)
        for s in (-1, 1):
            x = s * 0.487
            g.rod(tangerine, (x, side * (tip + 0.09), 0.034), (x, side * 1.034, total - 0.111), 0.073, 10)
            g.rod(pink, (x, side * tip, rise + 0.708), (x, side * 1.007, total + 0.783), 0.039, 10)
            for i in range(0, count, 2):
                y = side * (tip - step * i)
                g.rod(tangerine, (x, y, rise * (i + 1) - 0.059), (x, y, rise * (i + 1) + 0.731), 0.025, 8)
    # The lower chute is a swept trough with a curved runout.
    pts = [
        (1.062, 1.501),
        (1.372, 1.49),
        (1.568, 1.448),
        (3.712, 0.321),
        (4.001, 0.198),
        (4.25, 0.154),
        (4.62, 0.149),
    ]
    g.skin(
        blue,
        [
            [(x, y, z + t) for y, t in [(-0.46, 0), (0.46, 0), (0.46, -0.087), (-0.46, -0.087)]]
            for x, z in pts
        ],
    )
    for side in (-1, 1):
        g.pipe(blue, [(x, 0.455 * side, z + 0.078) for x, z in pts], 0.106, 10)
        for x, z in ((4.31, 0.149), (2.49, 0.957)):
            g.rod(iron, (x, side * 0.389, 0), (x, side * 0.389, z - 0.047), 0.059, 10)
    # Two concentric sweeps share an open lip at each end. The first
    # tangent leaves the deck horizontally, then rolls around the tower.
    path = [(-1.009, 0, 3.603), (-1.486, 0, 3.599), (-1.881, 0, 3.569)]
    for j in range(49):
        t = j / 48
        angle = 0.5 * pi + pi * t
        path.append((-2.318 + 1.568 * cos(angle), -1.568 + 1.568 * sin(angle), 3.421 - 2.563 * t))
    path += [(-1.799, -3.136, 0.723), (-1.409, -3.136, 0.665), (-1.102, -3.136, 0.648)]
    path = [Vector(v) for v in path]

    def ring(i, r):
        tangent = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        u = tangent.cross(Vector((0, 0, 1))).normalized()
        v = tangent.cross(u)
        return [tuple(path[i] + r * (cos(j * tau / 24) * u + sin(j * tau / 24) * v)) for j in range(24)]

    g.skin(pink, [ring(i, 0.513) for i in range(len(path))], caps=False)
    g.skin(lacquer, [ring(i, 0.475) for i in reversed(range(len(path)))], caps=False)
    for i in range(3, len(path) - 2, 8):
        seam = ring(i, 0.512)
        g.pipe(lacquer, seam + [seam[0]], 0.021, 8)
    for i in (0, len(path) - 1):
        g.skin(pink, [ring(i, 0.513), ring(i, 0.475)], caps=False)
        lip = ring(i, 0.489)
        g.pipe(tangerine, lip + [lip[0]], 0.043, 9)
    for i in (16, 27, 43, 52):
        x, y, z = path[i]
        g.rod(iron, (x, y, 0), (x, y, z - 0.452), 0.074, 10)
        g.turn(tangerine, x, y, [(0, 0.122), (0.21, 0.114), (0.261, 0.078)], 12)


def park_map(g):
    for x in (-1.425, 1.425):
        g.box(iron, x, 0, 1.234, 0.126, 0.12, 2.467)
    g.box(iron, 0, 0, 1.489, 2.901, 0.082, 1.647)
    g.box(ivory, 0, -0.051, 1.491, 2.717, 0.03, 1.469)
    g.box(vine, 0, -0.084, 2.039, 2.609, 0.041, 0.294)
    typeface(g, trim, "西公園   /   WEST PARK", 0, -0.109, 2.041, 0.149)
    g.box(vine, -0.479, -0.077, 1.337, 1.439, 0.013, 0.828)
    for i in range(31):
        x = -1.178 + i * 0.046
        g.box(sun, x, -0.086, 1.33 + 0.12 * sin(i * 0.33), 0.067, 0.003, 0.099)
    for i, c in enumerate([blue, tangerine, pink]):
        z = 1.625 - 0.27 * i
        g.rod(c, (0.437, -0.069, z), (0.437, -0.086, z), 0.078, 12)
        typeface(g, iron, ["広場", "休憩所", "遊具"][i], 0.851, -0.087, z, 0.105)
    g.box(iron, 0, 0, 2.419, 3.111, 0.706, 0.133)


def west_park(group):
    x, y = -292.25, -36.11
    g = Form()
    g.box(walk, x, y, 0.067, 76.5, 28.78, 0.16)
    g.box(green, x, y, 0.159, 73.529, 26.103, 0.025)
    # Sweep three bands along exactly the same radius so their joints stay closed.
    for center, width, z, m in [
        (0, 2.247, 0.183, stone),
        (-2.324, 0.088, 0.204, ivory),
        (2.324, 0.088, 0.204, ivory),
    ]:
        pts = []
        for j in range(121):
            u = j / 120
            v = -38.25 + 76.5 * u
            for s in (-1, 1):
                pts.append((x + v, y + 1.396 * sin(v * 0.185) + center + s * width, z))
        g.add(m, pts, [(k, k + 2, k + 3, k + 1) for k in range(0, 240, 2)])
    g.box(stone, x + 7.463, y + 7.359, 0.194, 17.371, 10.224, 0.042)
    g.box(stone, x - 9.39, y - 7.373, 0.193, 10.639, 10.443, 0.041)
    item(group, gazebo, x - 9.419, y - 8.712, 0.214, pi)
    for dx in (-10.697, -8.132):
        item(group, garden_seat, x + dx, y - 9.924, 0.502, pi)
    item(group, playground, x + 7.804, y + 8.213, 0.216, -pi / 2)
    item(group, park_map, x + 19.88, y + 6.553, 0.17, 1.119)
    for v in (-31, -23, -15, -7, 1, 9, 17, 25, 33):
        for s in (-1, 1):
            yy = y + 1.396 * sin(v * 0.185) + s * 3.663
            if (s == 1 and (0 < v <= 17 or v == 25)) or (s < 0 and -15 < v < -4):
                continue
            item(group, arc_lamp, x + v, yy, 0.172, 0, False)
            item(group, garden_seat, x + v - 1.877, yy, 0.172, 0 if s > 0 else pi)
            if v % 3:
                item(group, planter, x + v + 1.049, yy, 0.171, 0, v % 4)
    for i in range(17):
        for s in (-1, 1):
            v = (i - 8) * 4.155
            if s > 0 and 0 <= v < 22 or s < 0 and -16 < v < -3:
                continue
            item(
                group,
                summer_maple,
                x + v,
                y + s * (9.611 + 1.346 * cos(i * 6.95)),
                0.169,
                1.547 * i,
                i % 3,
                scale=1.031 + 0.208 * cos(i * 3.823),
            )
    g.finish("West park   /   curved walk and gardens", group)


def feature_trees(group):
    # Narrow strips have room for low clipped understory. Extra foliage softens
    # the silhouette of the street trees in the nearest three blocks.
    for i in range(10):
        x = 260.63 if not i else 257.1 + i * 7.674 - (2.26 if i in (6, 8) else 0)
        item(
            group,
            summer_maple,
            x,
            36.421,
            0.111,
            0.476 * i,
            i % 3,
            scale=0.796 + 0.083 * cos(i),
        )
        item(group, tree_grate, x, 36.421, 0.12)
    for i in range(8):
        item(
            group,
            summer_maple,
            -319.209 + i * 7.821,
            -49.693,
            0.161,
            0.599 * i,
            i % 3,
            scale=1.738 + 0.133 * cos(i),
        )
    for x, y in [(257.52, 11.32), (327.241, 11.32)]:
        for k in (-1, 1):
            item(group, bollard, x, y + 1.456 * k, 0.147)
    for x, y in [(258.482, -25.661), (260.41, -25.661), (286.126, -25.109), (327.643, -25.109)]:
        item(group, arc_lamp, x, y, 0.147, 0, False)
    for x in (256.748, 281.477, 306.553):
        item(group, sidewalk_sign, x + 3.339, -27.332, 0.2805, pi - 0.453, "COFFEE")
        item(group, florist, x + 4.657, -27.324, 0.281, pi)


def draw(parent):
    street.press = _Letterpress()
    try:
        feature_trees(collection("Boulevard   /   Edges and lighting", parent))
        shop_row(collection("Maple Street   /   Local shops", parent))
        plaza(collection("Academy stop   /   Café terraces", parent))
        west_park(collection("West park   /   Play court", parent))
    finally:
        street.press.close()
        street.press = None


DISTRICT_VIEWS = [
    ("marketlane", "Maple Street shops", (258.28, 10.721, 1.734), (292.556, 12.009, 2.411), 25.6, 0.068),
    ("freshfruit", "Greengrocer", (267.952, 10.174, 1.448), (271.529, 15.556, 2.016), 22, 0.079),
    ("busstop", "Academy bus stop", (266.277, -10.139, 1.857), (275.669, -25.813, 2.281), 29, 0.066),
    ("terracecafe", "Terrace café", (284.032, -25.793, 1.448), (292.616, -29.138, 1.491), 25.3, 0.034),
    ("playgarden", "West park", (-264.921, -35.693, 1.539), (-284.669, -30.927, 2.261), 26, 0.037),
    ("backlane", "Residential lane", (257.111, 31.389, 1.755), (296.441, 34.147, 2.949), 29, 0.05),
]
DISTRICT_REFS = {
    "marketlane": "outdoors/alley/alley-day.png",
    "freshfruit": "outdoors/alley/alley-day.png",
    "busstop": "outdoors/city-street/city-street-cloudy-empty.png",
    "terracecafe": "outdoors/shopping-and-leisure/outdoor-restaurant/outdoor-restaurant-day.png",
    "playgarden": "outdoors/park/park-day-empty.png",
}
