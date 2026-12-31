"""Café terraces and the street transit stop."""

from math import cos, pi, sin, tau

from craft import (
    brick,
    bulb,
    clear,
    gold,
    iron,
    ivory,
    navy,
    oak,
    shade,
    sill,
    teak,
    trim,
)
from joinery import Form, chrome, maple
from neighborhood.street import (
    aqua,
    arc_lamp,
    blue,
    cloth,
    copper,
    item,
    lacquer,
    night,
    paving_detail,
    pink,
    planter,
    reflection,
    sky,
    summer_maple,
    typeface,
    walk,
)


def parasol(g):
    g.turn(iron, 0, 0, [(0, 0.364), (0.063, 0.364), (0.121, 0.25), (0.136, 0.06), (3.075, 0.036)], 16)
    for i in range(12):
        a = i * tau / 12
        b = (i + 1) * tau / 12
        rings = []
        for r, z in ((1.842, 2.422), (1.842, 2.593), (0.566, 2.969), (0.067, 3.044)):
            rings.extend([(r * cos(k), r * sin(k), z) for k in (a, b)])
        g.add(cloth if i % 2 else pink, rings, [(i, i + 1, i + 3, i + 2) for i in (0, 2, 4)])
        # Stays reach the canopy edge and meet its radial seams.
        g.rod(teak, (0, 0, 2.024), (1.753 * cos(a), 1.753 * sin(a), 2.616), 0.012, 6)
        g.rod(iron, (0, 0, 3.045), (1.842 * cos(a), 1.842 * sin(a), 2.589), 0.014, 6)
    g.turn(oak, 0, 0, [(0.686, 0.441), (0.716, 0.749), (0.771, 0.758), (0.79, 0.732)], 30)
    g.ell(gold, 0, 0, 3.044, 0.076, 0.076, 0.092, 9)
    for i in range(4):
        a = i * pi / 2 + 0.153
        n = len(g.v)
        g.rounded(maple, 0, -1.031, 0.461, 0.473, 0.458, 0.051, 0.057, 0.006)
        for t in (-1, 1):
            g.pipe(
                iron,
                [
                    (t * 0.19, -1.241, 0.014),
                    (t * 0.19, -1.219, 0.448),
                    (t * 0.19, -0.872, 0.448),
                    (t * 0.19, -0.844, 0.014),
                ],
                0.019,
                8,
            )
            g.rod(iron, (t * 0.19, -1.219, 0.438), (t * 0.19, -1.302, 0.986), 0.017, 8)
        for j in range(3):
            g.box(maple, 0, -1.272 - j * 0.019, 0.731 + j * 0.096, 0.432, 0.043, 0.078)
        g.turn(trim, 0, -0.553, [(0.79, 0.081), (0.793, 0.098), (0.799, 0.088), (0.8, 0.057)], 20)
        g.pipe(
            trim,
            [
                (0.031 + 0.093 * cos(t), -0.553, 0.859 + 0.037 * sin(t))
                for t in [j * pi / 20 for j in range(-8, 9)]
            ],
            0.008,
            7,
        )
        g.turn(trim, 0, -0.553, [(0.797, 0.047), (0.905, 0.066), (0.905, 0.061), (0.809, 0.041)], 14)
        g.turn(teak, 0, -0.553, [(0.891, 0.058), (0.895, 0.059)], 12)
        g.transform(n, lambda x, y, z, a=a: (x * cos(a) - y * sin(a), x * sin(a) + y * cos(a), z))


def transit_canopy(g):
    for x in (-3.24, 0, 3.24):
        g.box(iron, x, -0.703, 1.447, 0.11, 0.121, 2.886)
        g.pipe(chrome, [(x, -0.702, 2.276), (x, 0.097, 2.744), (x, 1.388, 2.789)], 0.042, 8)
        for j in range(3):
            g.box(navy, x, -0.778, 0.642 + 0.136 * j, 0.126, 0.021, 0.082)
    g.box(navy, 0, 0.172, 2.891, 7.202, 2.745, 0.213)
    g.box(trim, 0, 0.172, 3.017, 7.355, 2.816, 0.049)
    for j in range(2):
        x = -1.62 + 3.24 * j
        g.box(clear, x, -0.729, 1.518, 3.173, 0.018, 2.539)
        g.box(bulb, x, 0.469, 2.766, 2.227, 0.265, 0.038)
    g.box(navy, 0, 1.553, 2.663, 6.55, 0.088, 0.418)
    n = len(g.v)
    typeface(g, trim, "学園前   /   ACADEMY", 0, -0.047, 0, 0.194, 3.437)
    g.transform(n, lambda x, y, z: (-x, 1.553 - y, 2.669 + z))
    for j in range(7):
        x = (j - 3) * 0.739
        g.rounded(blue, x, 0.139, 0.468, 0.632, 0.506, 0.132, 0.051, 0.023)
        g.rounded(blue, x, -0.139, 0.708, 0.632, 0.081, 0.499, 0.031, 0.01)
        g.box(iron, x, 0.129, 0.222, 0.092, 0.271, 0.429)
        g.rounded(chrome, x, 0.112, 0.013, 0.27, 0.39, 0.026, 0.032, 0.006)
        for s in (-1, 1):
            g.pipe(
                iron,
                [(x + s * 0.19, 0.123, 0.391), (x + s * 0.19, -0.183, 0.398), (x + s * 0.19, -0.183, 0.843)],
                0.027,
                7,
            )
    g.box(iron, -3.927, 0, 1.242, 0.082, 0.09, 2.483)
    g.rod(trim, (-3.927, -0.072, 2.258), (-3.927, 0.079, 2.258), 0.365, 32)
    g.rod(lacquer, (-3.927, 0.079, 2.258), (-3.927, 0.093, 2.258), 0.319, 32)
    n = len(g.v)
    typeface(g, trim, "BUS", 0, -0.104, 0, 0.144)
    g.transform(n, lambda x, y, z: (-3.927 - x, -y, 2.258 + z))
    g.box(trim, -3.927, 0, 1.262, 0.576, 0.14, 0.816)
    for j in range(12):
        g.box(blue if not j else navy, -3.927, 0.072, 1.584 - 0.061 * j, 0.486, 0.006, 0.017 if j else 0.066)


def curtain_wall(g, level, storey, accent):
    """Projecting caps, staggered roller blinds, sun blades and split glazing on all four sides."""
    z = 3.25 * storey
    g.box(ivory, 0, 0, z + 3.29, 19.884, 16.129, 0.397)
    g.box(accent, 0, 0, z + 3.106, 19.935, 16.411, 0.119)
    g.box(sill, 0, 0, z + 0.343, 19.723, 16.241, 0.224)
    for s in (-1, 1):
        g.box(navy, 0, 7.831 * s, z + 1.816, 19.367, 0.29, 2.688)
        g.box(navy, 9.627 * s, 0, z + 1.822, 0.164, 15.45, 2.674)
        for k in range(9):
            x = (k - 4) * 2.107
            y = (k - 4) * 1.677
            variant = (k + 5 * storey + level + s) % 7
            g.box(night if not variant else sky, x, s * 8.012, z + 1.809, 2.041, 0.087, 2.469)
            g.box(night if variant == 2 else reflection, s * 9.729, y, z + 1.811, 0.081, 1.596, 2.466)
            if storey and variant in (1, 3, 6):
                d = 0.197 + 0.109 * variant
                g.box(shade, x, s * 8.056, z + 2.553 - d / 2, 2.018, 0.007, d)
                g.box(chrome, x, s * 8.067, z + 2.553 - d, 2.021, 0.037, 0.031)
            if storey and variant in (0, 5):
                g.box(shade, s * 9.769, y, z + 2.333, 0.009, 1.574, 0.445)
        for i in range(8):
            # Deep vertical aluminium fins on the sides return around the corners.
            g.box(iron, (i - 3.5) * 2.107, s * 8.062, z + 1.746, 0.089, 0.181, 2.643)
            g.box(chrome, (i - 3.5) * 2.107, s * 8.159, z + 1.753, 0.031, 0.037, 2.619)
            depth = 0.394 if (i + level) % 3 == 0 else 0.151
            g.box(ivory, s * (9.69 + depth / 2), (i - 3.5) * 1.677, z + 1.745, depth, 0.115, 2.654)
        for height in (0.536, 2.574):
            g.box(iron, 0, s * 8.064, z + height, 19.068, 0.087, 0.074)
            g.box(iron, s * 9.759, 0, z + height, 0.129, 15.232, 0.075)
        for t in (-1, 1):
            g.box(ivory, s * 9.675, t * 7.844, z + 1.741, 0.506, 0.654, 2.681)
            g.box(accent, s * 9.916, t * 8.157, z + 1.747, 0.162, 0.161, 2.655)


def cafe_doors(g, x, accent):
    # Stained timber lining, a brass sunburst fanlight and a cast canopy bracket.
    g.box(teak, x, 8.184, 1.575, 2.451, 0.419, 3.123)
    g.box(oak, x, 8.438, 2.307, 2.473, 0.107, 0.101)
    g.box(oak, x, 8.417, 1.226, 0.089, 0.084, 2.205)
    g.arch(gold, x, 8.459, 2.342, 0.864, 0.456, 0.036, 0.043, 20)
    for j in range(1, 8):
        a = j * pi / 8
        g.rod(gold, (x, 8.46, 2.349), (x + 0.868 * cos(a), 8.46, 2.347 + 0.456 * sin(a)), 0.011, 6)
    g.rod(gold, (x, 8.427, 2.349), (x, 8.497, 2.349), 0.076, 12)
    for t in (-1, 1):
        u = x + t * 1.211
        g.box(oak, u, 8.289, 1.561, 0.173, 0.411, 3.071)
        g.box(gold, u, 8.493, 1.539, 0.028, 0.014, 2.715)
        g.box(copper, u, 8.297, 0.31, 0.209, 0.454, 0.612)
        g.box(ivory, u, 8.412, 2.945, 0.227, 0.317, 0.111)
        g.rod(copper, (u, 8.443, 2.54), (u, 8.909, 3.182), 0.028, 7)
        g.box(copper, u, 8.669, 3.168, 0.064, 0.678, 0.186)
        g.box(accent, x + t * 0.584, 8.442, 0.321, 1.066, 0.027, 0.451)
        g.box(gold, x + t * 0.584, 8.46, 0.507, 1.024, 0.018, 0.024)


def glass_house(g, level):
    h = level * 3.25 + 0.43
    accent = {3: navy, 4: aqua, 6: lacquer}[level]
    g.box(iron, 0, 0, h / 2, 19.11, 15.346, h)
    for j in range(level):
        curtain_wall(g, level, j, accent)
    g.box(shade, 0, 0, 0.125, 19.672, 16.128, 0.245)
    g.box(shade, 0, 0, h + 0.49, 19.632, 15.856, 0.967)
    g.box(ivory, 0, 0, h + 0.973, 20.021, 16.289, 0.171)
    g.box(ivory, 1.927, 0, h + 2.161, 7.254, 6.511, 2.485)
    g.box(sill, 1.927, 0, h + 3.452, 7.586, 6.784, 0.178)
    for s in (-1, 1):
        g.box(iron, 1.927, s * 3.287, h + 2.231, 6.581, 0.076, 1.517)
        for i in range(8):
            g.box(sill, 1.927, s * 3.351, h + 1.602 + i * 0.179, 6.412, 0.126, 0.087)
    # Two-leaf service entrance on the pavement behind each terrace.
    g.box(ivory, 0, -8.129, 1.335, 2.365, 0.21, 2.661)
    g.box(accent, 0, -8.521, 2.714, 2.678, 1.128, 0.148)
    for s in (-1, 1):
        g.box(iron, s * 0.535, -8.244, 1.273, 1.01, 0.088, 2.475)
        g.box(reflection, s * 0.535, -8.296, 1.726, 0.897, 0.031, 1.273)
        g.box(chrome, s * 0.123, -8.299, 1.003, 0.038, 0.137, 0.316)
    g.box(teak, 0, 8.387, 3.317, 18.761, 1.237, 0.137)
    for i in range(5):
        n = len(g.v)
        typeface(g, trim, ["COFFEE", "GARDEN", "BAKERY", "GARDEN", "COFFEE"][i], 0, -0.022, 0, 0.159)
        g.transform(n, lambda x, y, z, i=i: ((i - 2) * 3.744 - x, 9.048 - y, z + 3.191))
    for i in range(4):
        x = (i - 1.5) * 3.744
        g.box(copper, x, 8.742, 3.231, 0.693, 0.362, 0.056)
        g.box(bulb, x, 8.742, 3.195, 0.619, 0.291, 0.076)
        g.box(brick, x, 8.211, 1.624, 0.761, 0.387, 3.219)
        for z, dh in ((0.244, 0.479), (2.963, 0.162), (3.146, 0.213)):
            g.box(ivory, x, 8.274, z, 0.857, 0.439, dh)
        g.box(copper, x, 8.418, 1.971, 0.266, 0.127, 0.582)
        g.box(bulb, x, 8.503, 1.971, 0.183, 0.117, 0.448)
        for z in (1.731, 2.213):
            g.box(iron, x, 8.505, z, 0.245, 0.179, 0.047)
    g.box(accent, 0, 9.029, 3.188, 18.761, 0.047, 0.267)
    for z in (3.055, 3.315):
        g.box(gold, 0, 9.031, z, 18.796, 0.069, 0.021)
    for i in range(5):
        x = (i - 2) * 3.744
        cafe_doors(g, x, accent)
        for s in (-1, 1):
            g.box(sky, x + 0.583 * s, 8.414, 1.462, 1.084, 0.053, 2.738)
            g.pipe(
                chrome,
                [
                    (x + s * 0.216, 8.419, 1.096),
                    (x + s * 0.216, 8.586, 1.096),
                    (x + s * 0.216, 8.586, 1.756),
                    (x + s * 0.216, 8.419, 1.756),
                ],
                0.021,
                8,
            )
            g.box(trim, x + s * 0.586, 8.448, 0.394, 1.084, 0.033, 0.196)
            for z in (1.329, 1.407):
                g.box(cloth, x + s * 0.586, 8.447, z, 1.078, 0.012, 0.031)


def plaza(group):
    # Coping and tactile strip run up to the arcade crossing. The bus shelters
    # face the academy avenue. The open café is set back from the through path.
    g = Form()
    g.slab(walk, 254, 330.5, -50.5, -21.72, 0.014, 0.147)
    for i in range(37):
        item(group, paving_detail, 255.329 + i * 2.017, -22.63, 0.147)
    for j, x in enumerate((266.283, 291.071, 316.088)):
        item(group, glass_house, x, -41.05, 0.147, 0, (4, 6, 3)[j])
        item(group, planter, x - 8.304, -29.978, 0.147, 0, j)
        item(group, planter, x + 8.304, -29.978, 0.147, 0, j + 1)
        g.box(maple, x, -29.332, 0.214, 15.293, 5.487, 0.133)
        for t in range(31):
            g.box(teak, x, -31.972 + 0.176 * t, 0.282, 15.287, 0.004, 0.004)
        for k in range(3):
            item(group, parasol, x + (k - 1) * 4.846, -29.482, 0.281)
        item(group, arc_lamp, x + 12.709, -25.487, 0.147, 0, False)
        item(group, summer_maple, x + 10.63, -28.993, 0.147, 0, j)
    item(group, transit_canopy, 273.466, -25.013, 0.147)
    for i in range(6):
        item(group, planter, 282.213 + i * 1.097, -24.349, 0.147, 0, i % 3)
    g.finish("Station square   /   Promenade", group)
