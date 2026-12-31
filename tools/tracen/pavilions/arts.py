"""Club workshop equipment for painting and music."""

from math import cos, pi, sin, tau
from random import Random

from craft import bronze, gold, iron, ivory, navy, sage, sill, teak, trim
from joinery import arc_rect, ash, chrome, maple
from mathutils import Vector
from pavilions import west_fixtures as f
from pavilions.structure import palette, slate, terra, twilight
from school_clubs.music import ink_mark, pedal


def landscape(g, k):
    """Layered miniature landscape on canvas, including folded paper mountains."""
    g.box(ash, 0, 0, 0, 1.134, 0.051, 0.815)
    g.box(f.canvas, 0, -0.03, 0, 1.093, 0.014, 0.776)
    sky = (f.blue, f.blossom, slate)[k]
    g.box(sky, 0, -0.039, 0, 1, 0.006, 0.682)
    x = 0.197 - k * 0.136
    g.rod(f.sun if k < 2 else trim, (x, -0.042, 0.174), (x, -0.045, 0.174), 0.078, 28)
    rng = Random(39 + k)
    for i, c in enumerate((sage, f.moss, navy)):
        pts = [(-0.499, -0.341), (0.499, -0.341)]
        pts.extend(
            [
                (
                    0.499 - j * 0.998 / 33,
                    0.031 - 0.103 * i + cos(0.314 * j + k + i) * 0.071 + 0.024 * rng.random(),
                )
                for j in range(34)
            ]
        )
        g.polygon(c, pts, -0.046 - 0.002 * i, 0.0016)
    for i in range(17):
        x = rng.uniform(-0.438, 0.438)
        z = rng.uniform(-0.324, -0.195)
        g.box(twilight if k else sage, x, -0.052, z, 0.007 + 0.074 * rng.random(), 0.001, 0.007)
    if k == 2:
        for i in range(45):
            x, z = rng.uniform(-0.47, 0.47), rng.uniform(0.108, 0.327)
            g.rod(trim, (x, -0.043, z), (x, -0.046, z), 0.004, 6)


def easel(g, k):
    for s in (-1, 1):
        g.rod(ash, (s * 0.39, -0.186, 0), (s * 0.132, 0.157, 1.893), 0.033, 8, flat_caps=True, foot_z=0)
    g.rod(ash, (0, 0.647, 0), (0, 0.143, 1.759), 0.038, 8, flat_caps=True, foot_z=0)
    g.rod(bronze, (-0.193, 0.137, 1.753), (0.193, 0.137, 1.753), 0.013, 10, flat_caps=True)
    for side in (-1, 1):
        g.rod(iron, (side * 0.174, 0.137, 1.753), (side * 0.189, 0.137, 1.753), 0.028, 12, flat_caps=True)
        g.rod(bronze, (side * 0.188, 0.137, 1.753), (side * 0.203, 0.137, 1.753), 0.02, 6, flat_caps=True)
    # Keep the original 187 mm leading edge clear of the painter's
    # capsule. A shallow row of pans fits between the roll and the frame.
    g.box(maple, 0, -0.081, 0.803, 1.02, 0.212, 0.055)
    g.rod(teak, (-0.491, -0.182, 0.831), (0.491, -0.182, 0.831), 0.005, 8, flat_caps=True)
    g.rounded(teak, 0, -0.095, 0.829, 0.958, 0.082, 0.007, 0.012, 0.002, 1)
    g.box(teak, 0, 0.089, 1.323, 0.097, 0.097, 1.426)
    g.rounded(ash, 0, 0.08, 1.678, 0.253, 0.154, 0.051, 0.017, 0.005, 1)
    g.rod(bronze, (0, 0.005, 1.678), (0, -0.023, 1.678), 0.019, 8, flat_caps=True)
    start = len(g.v)
    landscape(g, k)
    g.skin(
        maple,
        [[(u, y, -v) for u, v in arc_rect(1.134 + 2 * d, 0.815 + 2 * d, 0.018 + d, 2)]
         for y, d in ((-0.024, -0.016), (-0.038, -0.01), (-0.038, -0.004), (-0.023, 0.002), (0.017, 0.002))],
        smooth=False, caps=False,
    )
    g.transform(start, lambda x, y, z: (x, y + 0.168 * z - 0.034, z + 1.24))
    for i, m in enumerate(palette):
        x = (i - 2.5) * 0.066
        g.rounded(m, x, -0.16, 0.84, 0.052, 0.032, 0.019, 0.009, 0.003, 1)


def brush_pot(g):
    g.turn(terra, 0, 0, [(0.002, 0.057), (0.166, 0.083), (0.169, 0.076), (0.014, 0.051)], 18)
    for i, c in enumerate(palette * 2):
        a = i * tau / 12
        v = Vector((0.1 * cos(a), 0.1 * sin(a), 0.283 + 0.074 * cos(i * 7)))
        g.rod(maple, v * 0.174, v, 0.005, 7)
        g.rod(chrome, v * 0.862, v, 0.006, 7)
        g.rod(c, v, v * 1.117, 0.009, 8, 0.002)


def pavilion_model(g):
    g.rounded(ash, 0, 0, 0.036, 1.019, 0.772, 0.072, 0.027, 0.004)
    g.box(sage, 0, 0, 0.076, 0.981, 0.735, 0.009)
    for s in (-1, 1):
        if s == -1:
            g.box(ivory, 0, 0.081, 0.171, 0.831, 0.164, 0.187)
        for i in range(12):
            g.box(f.blue, (i - 5.5) * 0.066, -0.003, 0.137 + 0.064 * (s + 1) / 2, 0.045, 0.008, 0.036)
        g.box(ivory, s * 0.341, -0.1, 0.146, 0.149, 0.254, 0.134)
        g.box(navy, s * 0.341, -0.104, 0.216, 0.158, 0.259, 0.019)
    g.frustum(navy, 0, 0.081, 0.262, 0.324, 0.866, 0.198, 0.739, 0.037)
    g.box(ivory, 0, -0.003, 0.253, 0.143, 0.121, 0.351)
    g.frustum(navy, 0, -0.003, 0.421, 0.573, 0.166, 0.165, 0.017, 0.017)
    g.rod(gold, (0, -0.003, 0.571), (0, -0.003, 0.601), 0.006)
    g.box(navy, 0, -0.067, 0.139, 0.096, 0.015, 0.104)
    g.box(ivory, 0, -0.213, 0.083, 0.142, 0.291, 0.006)
    for i in range(8):
        x = (i // 4 * 2 - 1) * 0.141
        y = -0.122 - (i % 4) * 0.061
        g.rod(teak, (x, y, 0.081), (x, y, 0.136), 0.005)
        g.ell(f.moss, x, y, 0.146, 0.027, 0.03, 0.046, 7)


def upright_piano(g):
    g.rounded(f.ebony, 0, 0.128, 0.632, 1.563, 0.339, 1.264, 0.014, 0.006)
    g.rounded(f.ebony, 0, 0.128, 1.276, 1.599, 0.366, 0.031, 0.014, 0.004)
    g.box(bronze, 0, -0.047, 1.168, 1.501, 0.011, 0.013)
    g.rounded(f.ebony, 0, -0.171, 0.671, 1.554, 0.363, 0.107, 0.014, 0.005, 2)
    g.box(gold, 0, -0.354, 0.68, 1.528, 0.011, 0.013)
    for s in (-1, 1):
        x = s * 0.727
        g.rounded(f.ebony, x, -0.174, 0.741, 0.101, 0.382, 0.17, 0.028, 0.006)
        g.turn(
            f.ebony,
            x,
            -0.282,
            [
                (0.046, 0.051),
                (0.105, 0.054),
                (0.14, 0.032),
                (0.36, 0.037),
                (0.533, 0.055),
                (0.567, 0.069),
                (0.628, 0.063),
            ],
            16,
        )
        g.box(f.ebony, x, -0.065, 0.071, 0.128, 0.648, 0.107)
        g.turn(gold, x, -0.327, [(0, 0.029), (0.042, 0.034)], 12)
    for i in range(52):
        x = (i - 25.5) * 0.0254
        g.box(trim, x, -0.199, 0.738, 0.0244, 0.308, 0.027)
        if i % 7 not in (1, 4) and i != 51:
            g.box(f.ebony, x + 0.0127, -0.138, 0.761, 0.015, 0.182, 0.032)
    g.rounded(f.ebony, 0, -0.06, 0.093, 0.296, 0.048, 0.077, 0.012, 0.005, 2)
    for i in (-1, 0, 1):
        x = 0.068 * i
        g.rod(bronze, (x, -0.082, 0.088), (x, -0.089, 0.088), 0.022, 12, flat_caps=True)
        pedal(g, gold, x, (-0.081, 0.088), (-0.227, 0.054))
    f.label(g, gold, "TRACEN", 0, -0.046, 0.809, 0.031)
    for side in (-1, 1):
        g.rod(bronze, (side * 0.686, -0.068, 1.258), (side * 0.611, -0.068, 1.258), 0.009, 10)
        g.box(f.ebony, side * 0.688, -0.225, 0.635, 0.087, 0.193, 0.028)
        for i in range(3):
            g.rod(
                gold,
                (side * (0.553 + 0.025 * i), -0.052, 1.177),
                (side * (0.553 + 0.025 * i), -0.058, 1.177),
                0.005,
                7,
            )
    # Felt key stop and a brass piano hinge with visible knuckles.
    g.box(f.rose, 0, -0.047, 0.779, 1.365, 0.011, 0.012)
    for i in range(19):
        x = (i - 9) * 0.074
        g.rod(bronze, (x - 0.036, -0.048, 1.24), (x + 0.036, -0.048, 1.24), 0.006, 7)
    g.rounded(f.ebony, 0, -0.091, 0.861, 0.626, 0.206, 0.029, 0.023, 0.006, 2)
    g.rod(bronze, (-0.285, -0.188, 0.876), (0.285, -0.188, 0.876), 0.007, 10, flat_caps=True)
    for side in (-1, 1):
        g.rod(gold, (side * 0.239, -0.061, 0.875), (side * 0.239, -0.061, 1.172), 0.007, 8)
        g.rod(bronze, (side * 0.239, -0.041, 1.157), (side * 0.239, -0.072, 1.157), 0.012, 10)
    for s in (-1, 1):
        x = s * 0.106
        g.box(f.canvas, x, -0.069, 1.02, 0.209, 0.011, 0.289)
        for i in range(4):
            for j in range(5):
                ink_mark(g, iron, x, -0.075, 0.927 + i * 0.057 + j * 0.006, 0.168, 0.0008)
            for j in range(12):
                h = 0.927 + i * 0.057 + 0.006 * ((j + i) % 4)
                ink_mark(g, iron, x - 0.071 + j * 0.013, -0.0756, h, 0.007, 0.006)
                ink_mark(g, iron, x - 0.068 + j * 0.013, -0.0759, h + 0.008, 0.001, 0.016)
    # Preserve the original seat bounds measured beyond the key front.
    g.rounded(f.ebony, 0, -0.781, 0.419, 0.868, 0.388, 0.048, 0.042, 0.009, 2)
    g.rounded(f.rose, 0, -0.781, 0.475, 0.861, 0.381, 0.072, 0.047, 0.025)
    g.rounded(bronze, 0, -0.781, 0.444, 0.857, 0.377, 0.008, 0.044, 0.003, 2)
    for s in (-1, 1):
        for t in (-1, 1):
            g.frustum(f.ebony, 0.363 * s, -0.781 + 0.126 * t, 0, 0.413, 0.041, 0.041, 0.067, 0.067)


def percussion(g):
    # Bass drum with separate rims and ten tensioning rods.
    g.rod(f.rose, (0, -0.255, 0.382), (0, 0.236, 0.382), 0.335, 32)
    for s in (-1, 1):
        g.rod(chrome, (0, s * 0.223, 0.382), (0, s * 0.271, 0.382), 0.352, 36)
        g.rod(trim, (0, s * 0.271, 0.382), (0, s * 0.274, 0.382), 0.328, 36)
        g.rod(chrome, (s * 0.284, -0.114, 0.308), (s * 0.427, -0.264, 0.014), 0.014)
    f.label(g, iron, "TRACEN", 0, -0.276, 0.487, 0.076)
    for i in range(10):
        a = i * tau / 10
        x, z = 0.335 * cos(a), 0.382 + 0.335 * sin(a)
        g.rod(chrome, (x, -0.247, z), (x, 0.246, z), 0.011, 8)
    # The upper pair hangs from a shared tom mount above the kick shell.
    # A separate tripod under each drum would pass through the shell.
    g.rod(chrome, (0, 0.057, 0.701), (0, 0.057, 0.863), 0.021, 12)
    g.rod(chrome, (-0.155, 0.055, 0.817), (0.144, 0.055, 0.817), 0.014, 10)
    g.turn(iron, 0, 0.057, [(0.76, 0.033), (0.849, 0.033)], 8)
    g.rounded(iron, 0, 0.438, 0.016, 0.102, 0.312, 0.018, 0.032, 0.003)
    g.rod(chrome, (-0.052, 0.328, 0.143), (0.052, 0.328, 0.143), 0.012, 8)
    for t in (-1, 1):
        g.rod(chrome, (t * 0.042, 0.328, 0.019), (t * 0.042, 0.328, 0.144), 0.009, 8)
    g.rod(chrome, (0, 0.33, 0.146), (0, 0.358, 0.371), 0.006, 9)
    g.ell(f.canvas, 0, 0.356, 0.372, 0.021, 0.021, 0.027, 10)
    for x, y, h, r in (
        (-0.61, 0.279, 0.716, 0.248),
        (0.591, 0.394, 0.719, 0.229),
        (-0.211, 0.04, 1.043, 0.183),
        (0.197, 0.073, 1.02, 0.172),
    ):
        g.turn(f.rose, x, y, [(h - 0.283, r), (h, r)], 22)
        for z in (h - 0.275, h):
            g.turn(chrome, x, y, [(z - 0.016, r + 0.017), (z + 0.01, r + 0.017)], 24)
        g.turn(ivory, x, y, [(h + 0.009, r), (h + 0.012, r)], 24)
        for i in range(8):
            a = i * pi / 4
            xx, yy = x + (r + 0.008) * cos(a), y + (r + 0.008) * sin(a)
            g.rod(chrome, (xx, yy, h - 0.274), (xx, yy, h), 0.009, 6)
        if h > 1:
            continue
        g.rod(chrome, (x, y, 0.082), (x, y, h - 0.263), 0.018)
        for i in range(3):
            g.rod(
                chrome,
                (x, y, 0.213),
                (x + 0.206 * cos(i * tau / 3), y + 0.206 * sin(i * tau / 3), 0.012),
                0.009,
                6,
            )
    for x, y, h in ((-0.823, -0.248, 1.217), (0.704, -0.131, 1.308), (0.812, 0.651, 1.054)):
        g.rod(chrome, (x, y, 0.073), (x, y, h + 0.09), 0.013)
        for i in range(3):
            g.rod(
                chrome,
                (x, y, 0.312),
                (x + 0.259 * cos(i * tau / 3), y + 0.259 * sin(i * tau / 3), 0.012),
                0.011,
            )
        g.turn(
            gold,
            x,
            y,
            [(h, 0.293), (h + 0.005, 0.289), (h + 0.039, 0.088), (h + 0.072, 0.036), (h + 0.072, 0.008)],
            34,
        )
        g.turn(iron, x, y, [(h + 0.073, 0.015), (h + 0.098, 0.015)], 8)
    for k in range(2):
        x = 0.473 + 0.047 * k
        g.rod(maple, (x, 0.261, 0.741), (x + 0.221, 0.513, 0.741), 0.009, 9, 0.006)
        g.ell(maple, x + 0.229, 0.522, 0.741, 0.01, 0.013, 0.009, 7)
    g.turn(
        f.ebony,
        0,
        0.862,
        [(0.009, 0.201), (0.031, 0.201), (0.043, 0.05), (0.466, 0.041), (0.47, 0.19), (0.55, 0.205)],
        16,
    )


def speakers(g):
    g.rounded(f.ebony, 0, 0, 0.509, 0.545, 0.445, 1.018, 0.036, 0.008)
    for z, r in ((0.306, 0.209), (0.675, 0.116), (0.872, 0.071)):
        g.rod(chrome, (0, -0.215, z), (0, -0.226, z), r, 24)
        g.rod(f.rubber, (0, -0.226, z), (0, -0.236, z), r * 0.903, 24, r * 0.816)
        g.ell(f.ebony, 0, -0.232, z, r * 0.43, r * 0.1, r * 0.43, 12)


def console(g):
    g.rounded(iron, 0, 0, 0.039, 0.755, 0.503, 0.076, 0.029, 0.008)
    for i in range(12):
        x = (i - 5.5) * 0.059
        g.box(f.rubber, x, -0.118, 0.079, 0.012, 0.19, 0.006)
        g.box(trim, x, -0.11 + 0.074 * cos(1.4 * i), 0.091, 0.033, 0.032, 0.021)
        for j in range(5):
            g.turn(
                (f.rose, f.sun, sill, trim, f.blue)[j],
                x,
                0.018 + 0.047 * j,
                [(0.075, 0.014), (0.106, 0.014)],
                8,
            )
            g.box(iron, x, 0.018 + 0.047 * j, 0.107, 0.003, 0.016, 0.002, i + j)


def music_stand(g):
    g.rod(iron, (0, 0, 0.072), (0, 0, 1.245), 0.018, 12)
    for j in range(3):
        g.rod(iron, (0, 0, 0.257), (0.332 * cos(j * tau / 3), 0.332 * sin(j * tau / 3), 0.013), 0.013)
    start = len(g.v)
    g.box(iron, 0, 0, 0, 0.581, 0.015, 0.376)
    g.box(iron, 0, -0.04, -0.191, 0.587, 0.091, 0.029)
    for s in (-1, 1):
        x = s * 0.121
        g.box(f.canvas, x, -0.019, -0.013, 0.234, 0.013, 0.318)
        for i in range(4):
            for j in range(5):
                g.box(iron, x, -0.026, -0.119 + i * 0.067 + j * 0.007, 0.19, 0.001, 0.00095)
            for j in range(12):
                h = -0.119 + i * 0.067 + 0.007 * ((j + i) % 4)
                g.box(iron, x - 0.075 + j * 0.014, -0.027, h, 0.007, 0.001, 0.006)
                g.box(iron, x - 0.072 + j * 0.014, -0.027, h + 0.008, 0.001, 0.001, 0.016)
    g.transform(start, lambda x, y, z: (x, y + 0.438 * z, z + 1.225))
