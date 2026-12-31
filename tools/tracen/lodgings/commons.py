"""Shared lounge, refectory, study and circulation spaces."""

from math import cos, pi, sin, tau

from craft import Mesh, bronze, iron, ivory, oak, teak, trim
from lodgings import gallery
from lodgings.fittings import (
    cup,
    laptop,
    message_board,
    pendant,
    plant,
    puff,
    rug,
    sofa,
    spindle_chair,
)
from lodgings.site import (
    ash,
    at_house,
    cedar,
    celery,
    citrus,
    corn,
    dark,
    dove,
    flax,
    forest,
    ink,
    jade,
    join,
    leaf,
    moss,
    nightlight,
    orchid,
    petal,
    place_many,
    prints,
    repeat,
    rice,
    steel,
    stories,
    tile,
    tomato,
    visor,
)
from lodgings.utilities import utility_lighting


def salon():
    m = Mesh()
    for s in (-1, 1):
        x = 7.8 + s * 2.866
        m.box(moss, x, 5.41, 0.509, 4.503, 0.12, 1.013)
        m.box(ash, x, 5.351, 1.035, 4.522, 0.169, 0.084)
        m.box(cedar, x, 5.349, 0.091, 4.524, 0.19, 0.18)
    for x in (2.936, 6.43, 8.978, 12.571):
        m.box(dove, x, 5.359, 1.617, 0.313, 0.25, 3.234)
        m.box(moss, x, 5.266, 0.512, 0.315, 0.219, 1.023)
        m.box(ash, x, 5.184, 1.027, 0.352, 0.128, 0.068)
        m.box(ivory, x, 5.312, 2.963, 0.423, 0.321, 0.129)
    m.box(trim, 7.8, 5.131, 3.033, 10.252, 0.662, 0.23)
    m.box(steel, 7.8, 4.785, 3.176, 10.26, 0.076, 0.041)
    for x in (4.526, 7.304, 10.812):
        m.box(ivory, x, 2.167, 3.184, 1.368, 1.128, 0.115)
        m.box(nightlight, x, 2.167, 3.119, 1.255, 1.033, 0.037)
    for x in (3.555, 5.889, 8.95, 11.447):
        pendant(m, x, 4.342)
    # TV console with book dividers and an arched clock.
    x = 4.665
    m.box(ink, x, 5.031, 1.185, 2.311, 0.111, 1.178)
    m.box(visor, x, 4.967, 1.185, 2.238, 0.021, 1.108)
    for side in (-1, 1):
        m.box(teak, x + side * 1.117, 5.041, 0.062, 0.113, 0.49, 0.124)
    m.box(teak, x, 5.045, 0.536, 2.49, 0.584, 0.067)
    m.box(cedar, x, 5.045, 0.14, 2.374, 0.56, 0.093)
    m.box(dark, x, 5.301, 0.351, 2.376, 0.034, 0.387)
    for s in (-1, 1):
        for t in (0.541, 1.155):
            m.box(cedar, x + t * s, 5.044, 0.301, 0.051, 0.544, 0.477)
        m.box(ink, x + 0.883 * s, 5, 0.584, 0.063, 0.396, 0.028)
        for i in range(6):
            m.box(prints[i], x + s * (0.624 + i * 0.082), 4.983, 0.317, 0.065, 0.392, 0.258)
    m.box(iron, x, 5, 0.232, 0.713, 0.373, 0.092)
    m.box(steel, x, 4.808, 0.254, 0.613, 0.018, 0.061)
    m.box(ink, x, 4.797, 0.267, 0.439, 0.008, 0.008)
    for r, material in [(0.362, iron), (0.308, steel)]:
        m.arch(material, x, 5.327, 2.329, r, r, 0.054, 0.107, 34, 0.78 * pi, 2.22 * pi)
    m.rod(bronze, (x, 5.334, 2.303), (x, 5.103, 2.303), 0.217, 24)
    m.rod(trim, (x, 5.097, 2.303), (x, 5.115, 2.303), 0.192, 24)
    for j in range(12):
        a = tau * j / 12
        m.rod(
            ink,
            (x + 0.147 * cos(a), 5.084, 2.303 + 0.147 * sin(a)),
            (x + 0.184 * cos(a), 5.084, 2.303 + 0.184 * sin(a)),
            0.006,
            6,
        )
    for a in (0.81, 2.94):
        m.rod(ink, (x, 5.074, 2.303), (x + 0.135 * cos(a), 5.074, 2.303 + 0.135 * sin(a)), 0.009, 6)
    # The mounted training planner is drawn with enamel lines and magnetic markers.
    x = 10.789
    m.box(steel, x, 5.41, 1.938, 2.597, 0.112, 1.223)
    m.box(steel, x, 5.341, 1.938, 2.632, 0.109, 1.326)
    m.box(trim, x, 5.277, 1.938, 2.556, 0.025, 1.231)
    for i in range(3):
        c = (citrus, celery, petal)[i]
        r = 0.222 + 0.032 * i
        for s in (-1, 1):
            m.arch(c, x - 0.405 + s * 0.446, 5.256, 2.061, r, r, 0.028, 0.014, 14, (s - 2) * pi / 2, s * pi / 2)
            m.box(c, x - 0.405, 5.256, 2.061 + s * (r + 0.014), 0.907, 0.012, 0.024)
    for j in range(8):
        for i in range(4):
            m.box(
                (flax, celery, corn, petal, orchid)[(i * j + 1) % 5],
                x + 0.506 + i * 0.178,
                5.245,
                1.506 + j * 0.131,
                0.165,
                0.011,
                0.119,
            )
    for j in range(5):
        m.arch(
            prints[j], x - 1.043 + j * 0.298, 5.235, 1.571, 0.073, 0.074, 0.018, 0.018, 12, 0.78 * pi, 2.214 * pi
        )
    message_board(m, 6.803, 5.32, 1.932, 0.651)
    # Twin seating groups leave the route through the centre of the room open.
    rug(m, 4.908, 2.401, 3.731, 3.149)
    m.box(ash, 4.855, 2.565, 0.577, 1.889, 1.113, 0.066)
    for s in (-1, 1):
        for t in (-1, 1):
            m.rod(
                steel,
                (4.855 + s * 0.857, 2.565 + t * 0.447, 0.012),
                (4.855 + s * 0.857, 2.565 + t * 0.447, 0.563),
                0.023,
            )
    for i, (u, v) in enumerate([(4.34, 1.491), (5.265, 1.554), (6.239, 2.57), (4.57, 3.739), (3.481, 2.775)]):
        puff(m, [orchid, citrus, celery, petal, jade][i], u, v, 0.268, 0.583, 0.572, 0.5, 0.086 * i)
    plant(m, 5.395, 2.56, 0.614, 0.297)
    m.box(ink, 4.49, 2.332, 0.621, 0.311, 0.254, 0.022, 0.12)
    m.box(rice, 4.49, 2.332, 0.637, 0.286, 0.242, 0.017, 0.12)
    sofa(m, 9.851, 4.018, 0, tomato)
    sofa(m, 11.812, 2.176, -pi / 2, celery)
    m.box(oak, 9.717, 2.367, 0.053, 1.49, 0.627, 0.106)
    m.box(cedar, 9.717, 2.367, 0.123, 1.708, 0.714, 0.153)
    m.box(trim, 9.717, 2.367, 0.252, 1.824, 0.736, 0.351)
    m.box(visor, 9.717, 1.992, 0.248, 1.467, 0.022, 0.21)
    for j in range(4):
        m.box(prints[j], 9.327, 1.975, 0.172 + j * 0.04, 0.52, 0.021, 0.036)
    laptop(m, 9.994, 2.431, 0.4255)
    cup(m, 9.402, 2.239, 0.4275, tomato)
    for x, y in [(3.143, 4.59), (6.475, 4.91), (12.122, 4.478)]:
        plant(m, x, y, 0, 1.336, 25)
    place_many(m, "Shared lounge   /   cinema, reading rug and noticeboard", [(0, 0, 0.45, 0, None)], 0.003, segments=1)
    for x in (4.679, 9.682):
        at_house('Common room', x, 2.659, 3.454, 141, 2.094)


def refectory():
    m = Mesh()
    for x in (-4.666, -7.623, -10.56):
        y = 2.173
        m.box(ash, x, y, 0.76, 1.917, 0.986, 0.078)
        m.box(cedar, x, y, 0.687, 1.769, 0.838, 0.107)
        for s in (-1, 1):
            for t in (-1, 1):
                m.frustum(oak, x + 0.813 * s, y + 0.346 * t, 0, 0.716, 0.061, 0.061, 0.089, 0.089)
                spindle_chair(m, x + 0.519 * s, y + 0.827 * t, 0 if t > 0 else pi)
                m.box(corn, x + 0.489 * s, y + 0.264 * t, 0.802, 0.677, 0.392, 0.009)
                m.turn(
                    trim,
                    x + 0.489 * s,
                    y + 0.221 * t,
                    [(0.806, 0.099), (0.828, 0.149), (0.834, 0.146), (0.817, 0.097)],
                    14,
                )
                for j in (-1, 1):
                    m.rod(
                        teak,
                        (x + s * (0.192 + 0.011 * j), y + 0.159 * t, 0.811),
                        (x + s * (0.192 + 0.011 * j), y + 0.393 * t, 0.811),
                        0.004,
                        6,
                    )
                cup(m, x + 0.742 * s, y + 0.341 * t, 0.807, jade)
        pendant(m, x, y)
        plant(m, x, y, 0.803, 0.296, 10)
    for x in (-5.199, -10.425):
        m.box(teak, x, 5.051, 0.044, 3.64, 0.705, 0.088)
        m.box(oak, x, 5.051, 0.476, 3.731, 0.747, 0.927)
        m.box(ivory, x, 5.051, 0.945, 3.783, 0.802, 0.069)
        m.box(tile, x, 5.423, 1.425, 3.762, 0.054, 0.89)
        for j in range(6):
            u = x + (j - 2.5) * 0.592
            m.box(ash, u, 4.671, 0.479, 0.578, 0.05, 0.791)
            m.box(ink, u, 4.632, 0.765, 0.227, 0.038, 0.017)
            m.box(cedar, u, 5.226, 2.113, 0.588, 0.451, 0.764)
            m.box(oak, u, 4.994, 2.113, 0.535, 0.031, 0.706)
            m.box(steel, u, 4.964, 1.832, 0.147, 0.027, 0.014)
        for j in (-1, 1):
            m.box(steel, x + j * 0.316, 4.977, 1.169, 0.583, 0.56, 0.383)
            m.box(ink, x + j * 0.316, 4.691, 1.17, 0.454, 0.034, 0.283)
            m.box(visor, x + j * 0.316, 4.669, 1.171, 0.397, 0.012, 0.218)
            u = x + j * 0.316
            m.box(steel, u, 4.658, 1.172, 0.364, 0.022, 0.016)
            for k in (-1, 1):
                m.rod(ink, (u + k * 0.236, 4.706, 1.302), (u + k * 0.236, 4.649, 1.302), 0.028, 10)
                m.box(trim, u + k * 0.236, 4.647, 1.312, 0.006, 0.008, 0.017)
        for j in range(6):
            m.turn(rice, x + 1.181, 4.976, [(0.976 + 0.026 * j, 0.103), (1.003 + 0.026 * j, 0.15)], 14)
        plant(m, x - 1.211, 5.026, 0.989, 0.477, 12)
    place_many(m, "Refectory   /   dining places and warming counters", [(0, 0, 0.45, 0, None)], 0.003, segments=1)
    for x in (-4.741, -10.632):
        at_house('Refectory', x, 2.351, 3.463, 126, 2.11)


def reading():
    m = Mesh()
    utility_lighting(m)
    for side in (-1, 1):
        x = 1.829 * side
        m.box(cedar, 2.033 * side, 1.936, 1.21, 0.063, 2.443, 2.421)
        for y in (0.748, 1.919, 3.126):
            m.box(oak, x, y, 1.229, 0.418, 0.056, 2.447)
        for j in range(7):
            z = 0.133 + j * 0.385
            m.box(ash, x, 1.935, z, 0.438, 2.415, 0.048)
            if j == 6:
                continue
            for k in range(24):
                h = 0.193 + 0.12 * cos(0.32 * k + 1.2 * j) ** 2
                v = (0.824 if k < 12 else 2.009) + (k % 12) * 0.094
                m.box(prints[(j + k) % 8], x, v, z + 0.024 + h / 2, 0.28, 0.082, h)
                # Cloth spine labels face the central study table.
                if k % 3 == 1:
                    m.box(flax, x - 0.142 * side, v, z + 0.093, 0.006, 0.062, 0.035)
        for t in (-1, 1):
            spindle_chair(m, side * 0.554, 2.251 + 0.729 * t, 0 if t > 0 else pi)
    m.box(ash, 0, 2.251, 0.798, 2.081, 0.925, 0.068)
    for s in (-1, 1):
        m.frustum(oak, 0.847 * s, 2.251, 0, 0.791, 0.092, 0.824, 0.105, 0.742)
    laptop(m, 0.571, 2.232, 0.83)
    for j in range(3):
        m.box(prints[j], -0.596, 2.19, 0.853 + j * 0.043, 0.368, 0.278, 0.041, j * 0.103)
    place_many(m, "Study   /   library alcove", [(6.5, 34.88, z, 0, 1) for z in stories])


def circulation_detail():
    m = Mesh()
    gallery.fixed_fittings(m)
    for z in stories:
        for s in (-1, 1):
            # Framed planting studies hang on both sides of the stair.
            for k in range(2):
                y = 1.844 + k * 1.598
                m.box(oak, s * 2.464, y, z + 1.919, 0.062, 0.972, 1.139)
                m.box(flax, s * 2.423, y, z + 1.919, 0.032, 0.867, 1.038)
                m.box(jade if k else corn, s * 2.399, y, z + 1.919, 0.018, 0.733, 0.85)
                m.rod(citrus, (s * 2.372, y + 0.18, z + 2.125), (s * 2.396, y + 0.18, z + 2.125), 0.109, 14)
                landscape = Mesh()
                landscape.polygon(
                    leaf, [(-0.362, -0.411), (0.36, -0.411), (0.16, 0.009), (-0.123, -0.062)], 0, 0.022
                )
                landscape.polygon(forest, [(-0.362, -0.415), (0.341, -0.415), (-0.24, -0.126)], 0.028, 0.022)
                join(m, landscape, s * 2.384, y, z + 1.911, s * pi / 2)
            for i in range(5):
                y = 10.52 + i * 5
                # Books, postcards and potted plants on the gallery sills.
                bay = Mesh()
                x = s * 7.246
                bay.box(ash, x, y, 0.651, 0.335, 1.21, 0.041)
                for t in (-1, 1):
                    bay.box(cedar, s * 7.131, y + 0.429 * t, 0.561, 0.183, 0.071, 0.159)
                for k in range(3):
                    bay.box(
                        prints[(i + 2 * k) % 8], x, y + 0.205, 0.694 + k * 0.049, 0.217, 0.321, 0.042, 0.054 * k
                    )
                plant(bay, x, y - 0.31, 0.676, 0.33, 7)
                join(m, bay, z=z)
            for i in range(2):
                x = s * (4.312 + i * 1.537)
                gallery.light(m, x, 6.859, z)
            for y in (9.158, 16.237, 23.181, 29.587):
                gallery.light(m, s * 7.742, y, z, long_axis=True)
    gallery.mail_fittings(m)
    repeat(m, "Watercolours and window shelves")
    m = Mesh()
    gallery.letterboxes(m)
    place_many(m, "Reception   /   individual mailboxes", [(0, 0, 0.45, 0, None)], 0.002, segments=1)
