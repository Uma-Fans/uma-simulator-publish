"""The shared avenue, planting and courtyard seating."""

from math import cos, pi, sin, sqrt, tau
from random import Random

import bpy
from craft import Mesh, bronze, bulb, gold, iron, ivory, oak, paving, shade, teak
from joinery import Form
from lodgings.fittings import board, plant
from lodgings.site import (
    ash,
    bronzed,
    cedar,
    center,
    citrus,
    coordinates,
    forest,
    houses,
    ink,
    jamb,
    join,
    leaf,
    nightlight,
    ochre,
    pebble,
    petal,
    place_many,
    plaster,
    plinth,
    plots,
    repeat,
    ribbon,
    rice,
    rng,
    road,
    street,
    thistle,
)


def lane(sources):
    m = Mesh()
    m.box(road, center, -92.5, 0.011, 10.5, 133.0, 0.036)
    for s in (-1, 1):
        x = center + s * 5.292
        for i in range(74):
            m.box(ivory, x, -158.096 + i * (133 / 74), 0.038, 0.153, 133 / 74 - 0.012, 0.088)
        for i, y in enumerate((-42, -69, -108, -133)):
            if (i % 2 == 0) == (s == 1):
                cover = center + s * 3.421
                m.turn(shade, cover, y, [(0.025, 0.497), (0.032, 0.497)], 36)
                m.turn(iron, cover, y, [(0.029, 0.408), (0.035, 0.408)], 36)
                for j in range(-5, 6):
                    m.box(bronzed, cover, y + j * 0.059, 0.036, 2 * sqrt(0.134 - (j * 0.059) ** 2), 0.024, 0.005)
    for s, x, y, i in plots:
        m.box(paving, x + s * 8.637, y, 0.034, 8.08, 4.794, 0.049)
        m.box(paving, x + s * 2.403, y, 0.034, 4.666, 26.01, 0.049)
        m.box(paving, x - s * 16.3, y - 15.487, 0.024, 43.16, 2.824, 0.044)
        m.box(paving, x - s * 40, y, 0.024, 1.935, 31.97, 0.044)
        for k in (-1, 1):
            colx = x + s * 10.346
            coly = y + k * 10.4
            m.turn(
                iron,
                colx,
                coly,
                [
                    (0, 0.126),
                    (0.205, 0.124),
                    (0.287, 0.109),
                    (0.34, 0.074),
                    (0.655, 0.067),
                    (0.736, 0.099),
                    (0.768, 0.096),
                    (0.839, 0.047),
                    (3.704, 0.038),
                    (3.75, 0.134),
                ],
                14,
            )
            m.turn(bulb, colx, coly, [(3.75, 0.119), (4.109, 0.217)], 6, smooth=False)
            m.turn(
                iron,
                colx,
                coly,
                [(4.103, 0.258), (4.157, 0.27), (4.207, 0.144), (4.312, 0.049), (4.39, 0.009)],
                6,
                smooth=False,
            )
            for j in range(6):
                a = tau * j / 6
                m.rod(
                    iron,
                    (colx + 0.119 * cos(a), coly + 0.119 * sin(a), 3.735),
                    (colx + 0.219 * cos(a), coly + 0.219 * sin(a), 4.116),
                    0.013,
                    6,
                )
        if 'garden' in sources:
            g = sources['garden']
            g['tree'](x + s * 6.897, y - 7.07, rng.uniform(6.83, 8.01), 201 + i + s, group=street)
            g['tree'](x + s * 6.693, y + 8.337, rng.uniform(5.77, 6.734), 303 + i - s, group=street)

            for side in (-1, 1):
                for j in range(4):
                    bush = g['place'](
                        'Dorm   /   Boxwood',
                        g['hedge'][(j + i) % 3],
                        street,
                        (x + s * rng.uniform(9.3, 10.4), y + side * (4.717 + j * 1.09), 0.01),
                        rng.random() * tau,
                    )
                    bush.scale = (1.65, 1.28, rng.uniform(1.47, 1.857))
            for j in range(4):
                g['tree'](
                    x - s * rng.uniform(45, 74),
                    y + rng.uniform(-13, 12),
                    rng.uniform(7, 13),
                    i * 316 + j,
                    group=street,
                )
    m.box(plaster, center, -158.325, 1.38, 171.73, 0.451, 2.76)
    m.box(jamb, center, -158.325, 2.756, 171.91, 0.552, 0.145)
    m.box(plinth, center, -158.325, 0.241, 171.932, 0.543, 0.477)
    for j in range(23):
        m.box(ribbon, center + (j - 11) * 7.575, -158.325, 1.41, 0.457, 0.639, 2.83)
    if 'garden' in sources:
        for i in range(12):
            sources['garden']['tree'](center - 24 + 4 * i, -155.012, rng.uniform(6.4, 11.7), 910 + i, group=street)
    m.finish("Residence lane • stairs, cast curbs and street lighting", street)


def blossoms():
    m = Mesh()
    gen = Random(718)
    for i in range(103):
        x, y = gen.uniform(-0.354, 0.354), gen.uniform(-1.568, 1.568)
        h = gen.uniform(0.257, 0.714) - 0.235 * abs(x)
        m.rod(forest, (x, y, 0.087), (x, y, h), 0.008, 4)
        for j in range(6):
            a = j * 2.393 + i
            span = 0.054 + 0.073 * sin(4.63 * i) ** 2
            c, d = cos(a), sin(a)
            level = h * (0.24 + j * 0.094)
            m.add(
                forest if j < 2 or i % 3 else leaf,
                [
                    (x, y, level),
                    (x + c * span + d * 0.042, y + d * span - c * 0.042, level + 0.057),
                    (x + c * span * 1.58, y + d * span * 1.58, level + 0.038),
                    (x + c * span - d * 0.042, y + d * span + c * 0.042, level + 0.057),
                    (x + c * span, y + d * span, level + 0.084),
                ],
                [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)],
                True,
            )
        if i % 3:
            for j in range(5):
                a = tau * j / 5 + i
                pts = [(x, y, h)] + [
                    (x + r * cos(a + t), y + r * sin(a + t), h + dz)
                    for r, t, dz in [
                        (0.042, -0.593, 0.015),
                        (0.072, -0.2, 0.027),
                        (0.074, 0.27, 0.031),
                        (0.041, 0.617, 0.017),
                    ]
                ]
                m.add((rice, petal, thistle, citrus)[i % 4], pts, [(0, 1, 2, 3, 4)], True)
            m.turn(ochre, x, y, [(h, 0.023), (h + 0.021, 0.012)], 6)
    return m


def seat(m, x, y, a):
    bench = Form()
    for j in range(6):
        board(bench, cedar, 0, (j - 2.5) * 0.092, 0.469, 2.15, 0.081, 0.061, 0.025, 0)
    for j in range(4):
        bench.box(oak, 0, 0.262 + j * 0.03, 0.593 + j * 0.107, 2.13, 0.059, 0.095)
    for s in (-1, 1):
        for u in (-0.248, 0.208):
            bench.turn(iron, 0.829 * s, u, [(0.04, 0.062), (0.05, 0.062), (0.065, 0.037)], 10)
        for j in range(6):
            bench.turn(bronze, 0.829 * s, (j - 2.5) * 0.092, [(0.498, 0.009), (0.501, 0.009)], 7)
        bench.rod(iron, (s * 0.842, 0.187, 0.65), (s * 0.842, 0.322, 0.65), 0.017, 8)
        bench.box(iron, s * 0.829, 0, 0.409, 0.051, 0.517, 0.064)
        bench.rod(iron, (s * 0.829, 0.208, 0.046), (s * 0.829, 0.374, 0.962), 0.029)
        bench.rod(iron, (s * 0.829, -0.248, 0.049), (s * 0.829, -0.177, 0.412), 0.031)
        bench.rounded(iron, s * 0.842, 0, 0.663, 0.053, 0.451, 0.048, 0.026, 0)
        bench.rod(iron, (s * 0.842, -0.203, 0.463), (s * 0.842, -0.203, 0.654), 0.025)
        for i in range(4):
            bench.rod(
                bronze,
                (s * 0.831, 0.224 + i * 0.032, 0.598 + i * 0.104),
                (s * 0.831, 0.254 + i * 0.032, 0.598 + i * 0.104),
                0.011,
                6,
            )
    join(m, bench, x, y, 0, a)


def grounds(sources):
    m = Mesh()
    for x in (-5.613, 5.613):
        m.box(paving, x, 20.514, 0.014, 2.396, 25.027, 0.046)
        for t in (-1, 1):
            m.box(ash, x + 1.111 * t, 20.523, 0.041, 0.052, 24.968, 0.017)
    m.box(paving, 0, 20.516, 0.018, 2.455, 21.76, 0.051)
    for y in (10.85, 20.576, 31.682):
        m.box(paving, 0, y, 0.022, 8.877, 2.364, 0.056)
    # A single mortar bed fills the 25 mm joints between the garden flags.
    m.box(paving, 0, 20.133, 0.035, 2.129, 20.751, 0.063)
    for j in range(28):
        m.box(pebble, 0, 10.116 + j * 0.742, 0.0495, 2.132, 0.717, 0.038)
    # Benches look towards the centre path, with planted groups behind them.
    for s in (-1, 1):
        for y in (15.68, 25.37):
            m.box(pebble, s * 2.828, y, 0.016, 3.144, 3.705, 0.048)
            seat(m, s * 3.137, y, -s * pi / 2)
            for h, w, c in [(0.101, 0.898, ribbon), (0.174, 0.957, jamb), (0.187, 0.817, teak)]:
                m.box(c, s * 3.925, y, h, w, 3.41 + (w - 0.898) * 0.71, 0.053 if h > 0.15 else 0.157)
        for y in (12.962, 18.289, 23.111, 28.141):
            x = s * 1.821
            m.turn(
                iron, x, y, [(0.012, 0.118), (0.091, 0.118), (0.128, 0.075), (0.741, 0.065), (0.766, 0.096)], 10
            )
            m.turn(nightlight, x, y, [(0.766, 0.089), (0.921, 0.079)], 10)
            m.turn(iron, x, y, [(0.921, 0.116), (0.958, 0.115), (1.013, 0.017)], 10)
        for x in (s * 3.811, s * 11.812):
            for y in (-2.097, -3.391):
                m.turn(cedar, x, y, [(0.059, 0.266), (0.506, 0.329), (0.536, 0.354), (0.565, 0.351)], 12)
                m.turn(iron, x, y, [(0.484, 0.338), (0.509, 0.34)], 12)
                plant(m, x, y, 0.378, 1.022, 22)
        x = s * 6.793
        m.box(ribbon, x, -3.263, 0.102, 3.492, 0.941, 0.164)
        m.box(jamb, x, -3.263, 0.177, 3.538, 0.983, 0.064)
        m.box(teak, x, -3.263, 0.196, 3.39, 0.881, 0.044)
        seat(m, s * 10.357, -3.289, 0)
        m.box(bronzed, s * 2.257, -2.316, 1.945, 0.266, 0.168, 0.611)
        m.box(bulb, s * 2.257, -2.396, 1.952, 0.184, 0.121, 0.465)
        for t in (-1, 1):
            m.box(iron, s * 2.257, -2.401, 1.959 + t * 0.249, 0.221, 0.186, 0.033)
    # The canopy carries a separate editable name for each house.
    m.box(jamb, 0, -2.217, 3.317, 4.481, 0.125, 0.613)
    m.box(cedar, 0, -2.284, 3.269, 4.286, 0.087, 0.403)
    m.box(ink, 0, -2.337, 3.257, 4.191, 0.028, 0.357)
    # Aralia leaves share this modifier with the benches. Retain both
    # segments to preserve their evaluated triangles and wind coordinates.
    repeat(m, "Garden   /   benches, stone borders, timber tubs and lanterns", 0.003)
    rows = [(s * 3.925, y, 0.111, 0, None) for s in (-1, 1) for y in (15.68, 25.37)]
    rows.extend([(s * 6.793, -3.263, 0.119, pi / 2, None) for s in (-1, 1)])
    place_many(blossoms(), "Garden   /   summer flowers", rows)
    # Set the house names as native lettering so they can be changed in Blender.

    for i, p in enumerate(plots):
        color = "WEST" if p[0] > 0 else "EAST"
        data = bpy.data.curves.new('Residence name', 'FONT')
        data.body = f"{color}    •    RESIDENCE    {p[3] + 1:02d}"
        data.size = 0.218
        data.space_character = 1.28
        data.align_x = 'CENTER'
        data.align_y = 'CENTER'
        data.extrude = 0.006
        data.materials.append(gold)
        ob = bpy.data.objects.new('Lettering   /   ' + data.body, data)
        houses[i].objects.link(ob)
        ob.rotation_euler = (pi / 2, 0, p[0] * pi / 2)
        ob.location = coordinates(p, 0, -2.366, 3.24)
        if 'garden' in sources:
            tree = sources['garden']['tree']
            for u, v in [(-2.712, 13.135), (2.633, 27.916)]:
                x, y, _ = coordinates(p, u, v)
                tree(x, y, 5.729 + 0.264 * (i % 3), 341 + i + round(v), group=houses[i])
