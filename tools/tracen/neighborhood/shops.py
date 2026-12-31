"""Shopfronts, upper storeys, displays and street lighting."""

from math import cos, pi, sin
from random import Random

from craft import brick, bulb, gold, iron, ivory, oak, sage, shade, sill, teak, trim
from joinery import Form, arc_rect, chrome, maple
from mathutils import Vector
from neighborhood.street import (
    WIRE_OFFSETS,
    arc_lamp,
    cable_post,
    clay,
    cloth,
    copper,
    fascia,
    item,
    lacquer,
    leaf,
    night,
    pink,
    planter,
    reflection,
    shopnames,
    sky,
    stone,
    sun,
    tangerine,
    typeface,
    vine,
)


def window_box(g, x, y, z, seed):
    """A shallow, terracotta box hooked to the rail below the top tube."""
    rng = Random(947 + seed)
    g.frustum(clay, x, y, z - 0.864, z - 0.683, 1.353, 0.177, 1.486, 0.236)
    g.box(ivory, x, y, z - 0.677, 1.513, 0.254, 0.052)
    g.box(teak, x, y, z - 0.653, 1.434, 0.204, 0.024)
    for t in (-1, 1):
        g.box(iron, x + t * 0.481, y, z - 0.883, 0.041, 0.313, 0.047)
    for i in range(8):
        u = x + (i - 3.5) * 0.177
        height = rng.uniform(0.104, 0.184)
        g.ell(leaf[(i + seed) % 4], u, y, z - 0.596, 0.137, 0.146, height, 5)
        for offset in (-0.045, 0.045):
            g.ell((pink, trim, sun)[seed % 3], u + offset, y - 0.052,
                  z - 0.608 + height + rng.uniform(-0.037, 0.014), 0.043, 0.051, 0.041, 4)


def shop_flat(g, idx, k, s, z):
    """Paired sliding lights under a projecting lintel. Shallow Juliet balconies face the lane."""
    y = 5.047 + 5.047 * s
    joinery = (teak, iron, trim, copper)[idx % 4]
    g.box(ivory, 0, y + 0.157 * s, z - 1.041, 8.418, 0.646, 0.161)
    g.box(joinery, 0, y + 0.463 * s, z - 1.087, 8.382, 0.061, 0.043)
    for i in range(3):
        x = (i - 1) * 2.668
        g.box(iron, x, y + 0.056 * s, z, 2.177, 0.144, 1.862)
        g.box(trim, x, y + s * 0.107, z + 0.963, 2.354, 0.315, 0.104)
        g.box(joinery, x, y + s * 0.174, z + 0.526, 2.099, 0.05, 0.048)
        g.box(joinery, x, y + s * 0.168, z, 0.067, 0.067, 1.828)
        for t in (-1, 1):
            u = x + t * 0.525
            lit = (idx + k * 3 + i + t) % 5 == 0
            g.box(night if lit else reflection, u, y + 0.144 * s, z, 1.006, 0.036, 1.724)
            g.box(ivory, x + t * 1.104, y + s * 0.071, z, 0.11, 0.218, 1.898)
            # Half-drawn rush blinds, at irregular heights within the sash.
            if (idx + k + i + t) % 4 == 0:
                d = 0.142 + 0.189 * ((idx + i + 2 * k) % 3)
                g.box(cloth, u, y + s * 0.163, z + 0.509 - d / 2, 0.99, 0.009, d)
                g.box(oak, u, y + s * 0.171, z + 0.509 - d, 0.998, 0.019, 0.028)
        if idx % 3 != 2:
            rail_y = y + s * 0.406
            g.box(iron, x, rail_y, z - 0.279, 2.329, 0.067, 0.057)
            g.box(iron, x, rail_y, z - 0.896, 2.313, 0.039, 0.039)
            for t in (-1, 1):
                g.box(iron, x + t * 1.127, y + s * 0.204, z - 0.279, 0.054, 0.396, 0.049)
            # Juliet balusters are socketed into the upper rail. Their
            # ends below the lower crossbar remain exposed.
            for j in range(9):
                g.box(iron, x + (j - 4) * 0.281, rail_y, z - 0.63, 0.033, 0.033, 0.69, caps=(True, False))
            if s < 0 and (idx + k + i) % 3 == 0:
                window_box(g, x, y - 0.282, z, idx + k)


def shop_corners(g, idx, h):
    # The exposed end walls frame both ends of the lane. A full-depth shop window
    # here would run into the next building in the inner party-wall gaps.
    if idx in (0, 7, 8, 15):
        s = -1 if idx in (0, 15) else 1
        for y in (2.387, 7.707):
            g.box(brick, s * 4.256, y, 1.897, 0.152, 4.973, 3.786)
            g.box(teak, s * 4.337, y, 1.723, 0.176, 3.815, 2.411)
            for j in range(4):
                g.box(sky, s * 4.433, y + (j - 1.5) * 0.914, 1.723, 0.043, 0.859, 2.239)
            g.box(ivory, s * 4.393, y, 0.508, 0.316, 3.978, 0.137)
            g.box(oak, s * 4.456, y, 2.389, 0.042, 3.793, 0.067)
            g.box(fascia[idx % 8], s * 4.476, y, 3.064, 0.781, 4.103, 0.154)
            g.box(ivory, s * 4.322, y, 3.781, 0.289, 5.044, 0.178)
            for j in (-1, 1):
                g.rod(iron, (s * 4.321, y + 1.987 * j, 3.596), (s * 4.803, y + 1.987 * j, 3.107), 0.021, 6)
    # Cornice, rainwater heads, copper straps and a louvred rooftop service room.
    g.box(ivory, 0, 5.047, h - 0.176, 8.531, 10.428, 0.169)
    g.box(copper, 0, 5.047, h + 0.092, 8.638, 10.535, 0.078)
    for t in (-1, 1):
        g.box(ivory, t * 4.126, 5.047, h / 2 - 0.0975, 0.261, 10.206, h - 0.198)
        g.frustum(copper, t * 3.966, -0.093, h - 0.563, h - 0.278, 0.162, 0.196, 0.303, 0.296)
        for level in range(1, int(h), 2):
            g.turn(copper, t * 3.966, -0.074, [(level, 0.089), (level + 0.066, 0.089)], 8)
        y = 5.377 + t * 2.069
        g.box(iron, 0.973, y, h + 0.921, 2.63, 0.078, 1.029)
        for i in range(7):
            g.box(sill, 0.973, y + t * 0.063, h + 0.501 + i * 0.139, 2.497, 0.095, 0.061)


def block_wall(g, idx):
    """Street-facing row house. Rear lights, belted balconies and cooling coils."""
    rng = Random(893 + idx)
    h = 7.369 + 3.037 * rng.choice((0, 0, 1, 1, 2))
    c = (brick, sage, ivory, clay, shade, brick, ivory, sage)[idx % 8]
    paint = fascia[idx % 8]
    g.box(c, 0, 5.047, h / 2, 8.463, 10.094, h)
    g.box(trim, 0, 5.047, h, 8.552, 10.184, 0.243)
    g.box(sill, 0, 5.047, h + 0.119, 8.236, 9.996, 0.113)
    g.box(c, 0.973, 5.377, h + 0.926, 4.279, 4.084, 1.668)
    g.box(trim, 0.973, 5.377, h + 1.803, 4.468, 4.261, 0.169)
    shop_corners(g, idx, h)
    for k in range(1, round((h - 4.332) / 3.037) + 1):
        z = 5.391 + (k - 1) * 3.037
        for s in (-1, 1):
            shop_flat(g, idx, k, s, z)
            # Secondary windows visible on corner façades.
            for t in (-1, 1):
                g.box(sill, s * 4.249, 5.047 + 2.661 * t, z, 0.08, 3.824, 1.62)
                g.box(ivory, s * 4.282, 5.047 + 2.661 * t, z - 0.844, 0.173, 3.933, 0.112)
                g.box(ivory, s * 4.277, 5.047 + 2.661 * t, z + 0.841, 0.166, 3.929, 0.099)
                g.box(iron, s * 4.322, 5.047 + 2.661 * t, z + 0.417, 0.037, 3.795, 0.041)
                for j in range(3):
                    y = 5.047 + 2.661 * t + (j - 1) * 1.26
                    g.box(sky, s * 4.298, y, z, 0.044, 1.194, 1.51)
                    if (idx + k + j + s + t) % 5 == 2:
                        g.box(cloth, s * 4.321, y, z + 0.251, 0.009, 1.177, 0.302)
                        g.box(teak, s * 4.329, y, z + 0.106, 0.023, 1.187, 0.029)
    for t in (-1, 1):
        g.rod(sill, (t * 3.966, -0.074, 0.103), (t * 3.966, -0.074, h - 0.118), 0.072, 8)
        g.box(ivory, t * 2.536, 10.186, 1.781, 2.799, 0.198, 1.67)
        for j in (-1, 1):
            g.box(sky, t * 2.536 + j * 0.678, 10.29, 1.781, 1.28, 0.035, 1.531)
    for y, s in ((0, -1), (10.094, 1)):
        g.box(iron, 0, y + s * 0.05, 1.392, 1.818, 0.172, 2.778)
        for t in (-1, 1):
            g.box(sky, t * 0.423, y + s * 0.151, 1.453, 0.77, 0.022, 2.437)
            g.pipe(
                chrome,
                [
                    (t * 0.143, y + s * 0.157, 1.021),
                    (t * 0.143, y + s * 0.251, 1.021),
                    (t * 0.143, y + s * 0.251, 1.572),
                    (t * 0.143, y + s * 0.157, 1.572),
                ],
                0.026,
                8,
            )
            g.box(iron, t * 0.422, y + s * 0.161, 0.216, 0.788, 0.038, 0.172)
            # A pair of brass butt hinges on each shop door.
            for level in (0.521, 2.194):
                g.turn(gold, t * 0.831, y + s * 0.174, [(level, 0.028), (level + 0.114, 0.028)], 8)
        g.box(paint, 0, y + s * 0.441, 2.836, 2.524, 1.188, 0.095)
        g.box(teak, 0, y + s * 0.167, 2.336, 1.796, 0.082, 0.061)
        g.box(gold, 0, y + s * 0.169, 0.307, 1.778, 0.038, 0.017)
        for t in (-1, 1):
            g.box(oak, t * 0.941, y + s * 0.114, 1.378, 0.135, 0.307, 2.751)
            g.box(gold, t * 0.94, y + s * 0.258, 1.451, 0.026, 0.043, 2.448)
            g.box(copper, t * 0.94, y + s * 0.142, 0.132, 0.159, 0.296, 0.257)
            g.box(bulb, t * 0.393, y + s * 0.702, 2.786, 0.411, 0.161, 0.021)
            g.box(copper, t * 0.497, y + s * 0.184, 2.501, 0.029, 0.048, 0.271)
        g.arch(gold, 0, y + s * 0.176, 2.358, 0.327, 0.247, 0.024, 0.033, 14)
    # The shop sign, hanging blade and folded valance share a colour.
    jp, en = shopnames[idx]
    g.box(teak, 0, -0.126, 3.928, 7.647, 0.318, 0.92)
    g.box(paint, 0, -0.295, 3.928, 7.574, 0.056, 0.833)
    for s in (-1, 1):
        g.box(gold, s * 2.581, -0.331, 3.88, 2.249, 0.036, 0.019)
        g.box(gold, s * 3.711, -0.331, 3.88, 0.021, 0.036, 0.676)
        g.rod(gold, (s * 1.437, -0.317, 3.88), (s * 1.437, -0.354, 3.88), 0.071, 4)
        for t in (-1, 1):
            g.rod(gold, (s * 3.639, -0.315, 3.88 + t * 0.253),
                  (s * 3.639, -0.352, 3.88 + t * 0.253), 0.035, 8)
        g.box(teak, s * 2.536, 10.298, 1.007, 2.913, 0.301, 0.141)
        g.box(teak, s * 2.536, 10.302, 2.61, 2.923, 0.308, 0.12)
        g.box(iron, s * 2.536, 10.326, 2.172, 2.712, 0.063, 0.043)
        g.box(shade, s * 2.596, 10.171, 0.319, 3.056, 0.212, 0.632)
    typeface(g, trim, jp, -0.146, -0.325, 4.021, 0.43)
    typeface(g, cloth, en, -0.146, -0.325, 3.687, 0.124)
    g.box(iron, 3.623, -0.821, 4.771, 0.067, 0.936, 0.067)
    g.rod(iron, (3.623, -0.374, 4.312), (3.623, -0.374, 4.785), 0.042, 8)
    for v in (-0.534, -1.107):
        g.rod(copper, (3.623, v, 4.679), (3.623, v, 4.782), 0.031, 8)
    g.box(paint, 3.623, -0.826, 4.193, 0.173, 0.937, 1.017)
    for s in (-1, 1):
        n = len(g.v)
        g.box(cloth, 0, 0, 0, 0.86, 0.022, 0.936)
        typeface(g, paint, jp[0], 0, -0.012, 0.005, 0.592)
        g.transform(n, lambda x, y, z, s=s: (3.623 - s * (y - 0.103), -0.826 + s * x, 4.193 + z))
    g.box(chrome, 0, -0.176, 2.354, 6.871, 0.21, 0.039)
    for s in (-1, 1):
        g.box(iron, s * 1.689, -0.267, 2.241, 0.034, 0.074, 0.214)
        g.box(cloth, s * 1.689, -0.279, 1.737, 0.497, 0.031, 0.849)
        g.box(paint, s * 1.689, -0.307, 2.047, 0.459, 0.011, 0.121)
        for j in range(5):
            g.box(iron, s * 1.689, -0.304, 1.86 - j * 0.093, 0.341, 0.009, 0.019)
    for j in range(17):
        x = 0.441 * (j - 8)
        m = paint if idx % 3 == 1 or j % 2 else cloth
        g.polygon(
            m,
            [(x - 0.2205 * cos(i * pi / 6), 2.602 - 0.087 * sin(i * pi / 6)) for i in range(7)]
            + [(x + 0.2205, 2.821), (x - 0.2205, 2.821)],
            -1.368,
            0.036,
        )
        g.add(
            m,
            [(x + t * 0.2205, y, z) for y, z in ((-0.119, 3.47), (-1.368, 2.821)) for t in (-1, 1)],
            [(0, 2, 3, 1)],
        )
    for s in (-1, 1):
        x = s * 2.334
        g.box(teak, x, -0.116, 1.438, 2.666, 0.184, 2.748)
        g.box(oak, x, -0.224, 2.406, 2.654, 0.073, 0.056)
        g.box(paint, x, -0.213, 0.239, 2.534, 0.053, 0.271)
        g.box(ivory, s * 3.773, -0.117, 1.653, 0.207, 0.323, 3.292)
        g.box(shade, s * 3.773, -0.169, 0.361, 0.262, 0.386, 0.715)
        for t in (-1, 1):
            g.box(oak, x + t * 0.427, -0.221, 1.568, 0.051, 0.083, 2.214)
            g.box(gold, x + t * 0.847, -0.252, 2.542, 0.024, 0.028, 0.261)
        for j in range(3):
            g.box(sky if j != 1 else night, x + (j - 1) * 0.848, -0.218, 1.583, 0.798, 0.043, 2.107)
        g.box(maple, x, -0.291, 0.434, 2.75, 0.529, 0.113)
        g.box(iron, x, -0.592, 2.923, 0.043, 1.432, 0.055)
        g.rod(iron, (x, -0.039, 2.366), (x, -1.33, 2.925), 0.028, 7)
        g.turn(bulb, x, -0.953, [(2.927, 0.106), (2.992, 0.123)], 10)
    # Cooling coils face the service lane, clear of all sash openings.
    g.box(ivory, -3.119, 10.294, 3.385, 1.182, 0.466, 0.891)
    g.box(iron, -3.231, 10.527, 3.385, 0.864, 0.037, 0.785)
    for i in range(8):
        g.box(chrome, -3.231, 10.562, 3.061 + i * 0.093, 0.791, 0.069, 0.029)


def display_stall(g, k):
    g.rounded(teak, 0, 0, 0.412, 2.175, 0.668, 0.824, 0.025, 0.006)
    g.rounded(maple, 0, 0, 0.831, 2.311, 0.799, 0.093, 0.042, 0.009)
    for j in range(3):
        x = (j - 1) * 0.702
        g.box(oak, x, 0, 0.923, 0.661, 0.643, 0.086)
        g.box(maple, x, -0.327, 0.997, 0.681, 0.049, 0.188)
        g.box(ivory, x, -0.352, 0.996, 0.383, 0.007, 0.139)
        typeface(g, iron, ["200", "450", "350"][j], x, -0.358, 0.997, 0.079)
        for i in range(16):
            xx = x + ((i % 4) - 1.5) * 0.148
            yy = (i // 4 - 1.5) * 0.151
            g.ell((lacquer, sun, tangerine, leaf[4])[(j + k) % 4], xx, yy, 1.034, 0.071, 0.074, 0.074, 7)
            g.rod(vine, (xx, yy, 1.094), (xx + 0.011, yy, 1.119), 0.004, 4)


def shop_row(group):
    x, y = 292.25, 11.32
    p = Form()
    p.box(stone, x, y, 0.069, 76.5, 34.638, 0.156)
    pole_row = 3.252
    for s in (-1, 1):
        # Keep the guide strips inside the two rows of utility poles and stalls.
        # Bed the lower millimetre in the paving, leaving 4.643 m between strips.
        p.box(cloth, x, y + s * 2.371, 0.148, 76.479, 0.099, 0.004)
        for i in range(8):
            xx = x + (i - 3.5) * 8.763
            k = i + (8 if s < 0 else 0)
            a = 0 if s > 0 else pi
            item(group, block_wall, xx, y + s * 4.453, 0.147, a, k)
            item(group, planter, xx - 2.831 * s, y + s * 3.423, 0.147, a, k % 4)
            if k in (2, 12, 15):
                item(group, florist, xx + 2.031 * s, y + s * 3.392, 0.147, a)
            if k in (0, 1, 5, 8, 10, 13, 15):
                item(group, lanterns, xx - 2.224 * s, y + s * 3.331, 3.129, a, int(k % 2 == 0))
            if i % 2 == 1:
                item(
                    group, sidewalk_sign, xx - 1.311 * s, y + s * 3.254, 0.147, a - s * 0.349, shopnames[k][0]
                )
            item(group, display_shelf, xx - 2.349 * s, y + s * 3.936, 0.638, a, k % 2)
            # Centre each stall on its window, clear of both the door and the sill.
            if k in (1, 8, 10, 13):
                item(group, display_stall, xx + 2.304 * s, y + s * 3.475, 0.147, a, k % 3)
            if i % 2 == 0:
                item(group, arc_lamp, xx + 3.922, y + s * 3.234, 0.147, s * pi / 2, True)
            if i % 3 == 1:
                item(group, cable_post, xx - 4.192, y + s * pole_row, 0.147)
                if i < 7:
                    for offset in WIRE_OFFSETS:
                        yy = y + s * pole_row + offset
                        p.pipe(
                            iron,
                            [
                                (xx - 4.192 + 26.289 * u / 12, yy, 8.431 - 1.229 * sin(pi * u / 12))
                                for u in range(13)
                            ],
                            0.017,
                            5,
                        )
            if i % 2 == 1:
                p.turn(iron, xx, y + s * 1.141, [(0.146, 0.365), (0.152, 0.365)], 24)
                p.turn(sill, xx, y + s * 1.141, [(0.152, 0.325), (0.156, 0.325)], 24)
                for j in range(9):
                    p.box(
                        iron,
                        xx,
                        y + s * 1.141 + (j - 4) * 0.056,
                        0.16,
                        0.539 - 0.013 * (j - 4) ** 2,
                        0.024,
                        0.009,
                    )
    p.finish("Shopping lane   /   tiled arcade and services", group)


def sidewalk_sign(g, text):
    g.polygon(teak, [(u, 0.648 + v) for u, v in arc_rect(0.63, 1.103, 0.026, 1)], 0, 0.079)
    g.box(iron, 0, -0.046, 0.669, 0.54, 0.023, 0.976)
    for s in (-1, 1):
        g.rod(oak, (s * 0.291, 0.352, 0.007), (s * 0.291, 0, 1.156), 0.031, 8, flat_caps=True, foot_z=0)
        g.box(oak, s * 0.291, 0, 0.306, 0.053, 0.06, 0.607)
        g.box(iron, s * 0.291, 0, 0.010, 0.06, 0.067, 0.020)
    typeface(g, cloth, text, 0, -0.061, 1.004, 0.085, 0.441)
    for j in range(3):
        z = 0.793 - j * 0.183
        g.box(sun, 0, -0.062, z, 0.421, 0.002, 0.016)
        g.box(cloth, -0.067, -0.062, z - 0.066, 0.285, 0.002, 0.006)
        g.box(cloth, -0.087, -0.062, z - 0.107, 0.245, 0.002, 0.006)
        g.box(cloth, 0.163, -0.061, z - 0.089, 0.061, 0.002, 0.061)


def lanterns(g, k):
    for i in range(3):
        x = (i - 1) * 0.569
        g.rod(iron, (x, 0, 0), (x, 0, -0.371), 0.009, 7)
        g.turn(
            lacquer if k else cloth,
            x,
            0,
            [
                (-0.69, 0.093),
                (-0.629, 0.161),
                (-0.555, 0.187),
                (-0.379, 0.187),
                (-0.288, 0.148),
                (-0.231, 0.108),
            ],
            18,
        )
        for j in range(6):
            z = -0.591 + j * 0.052
            g.turn(iron, x, 0, [(z, 0.189), (z + 0.008, 0.189)], 18)
        for v in (-0.716, -0.24):
            g.turn(iron, x, 0, [(v, 0.119), (v + 0.049, 0.119)], 14)


def display_shelf(g, kind):
    rng = Random(43 + kind)
    g.box(copper, 0, 0.08, 0.641, 1.978, 0.081, 1.28)
    for x in (-0.978, 0.978):
        g.box(maple, x, 0, 0.661, 0.041, 0.344, 1.321)
    for i in range(3):
        h = 0.069 + 0.432 * i
        g.box(oak, 0, 0, h, 1.994, 0.358, 0.069)
        for j in range(12):
            x = (j - 5.5) * 0.153
            m = fascia[(j + kind * 3 + rng.randrange(2)) % 8]
            if kind == 0:
                g.box(m, x, -0.097, h + 0.196, 0.142, 0.164, 0.312)
                g.box(cloth, x, -0.18, h + 0.206, 0.122, 0.018, 0.12)
                for v in (0.216, 0.181):
                    g.box(iron, x, -0.191, h + v, 0.095, 0.01, 0.008)
            else:
                g.turn(
                    m,
                    x,
                    -0.091,
                    [(h + 0.031, 0.053), (h + 0.212, 0.061), (h + 0.244, 0.036), (h + 0.317, 0.032)],
                    10,
                )
                g.turn(cloth, x, -0.091, [(h + 0.08, 0.064), (h + 0.18, 0.064)], 10)
                g.turn(gold, x, -0.091, [(h + 0.307, 0.034), (h + 0.329, 0.034)], 10)


def florist(g):
    for i in range(3):
        x = (i - 1) * 0.445
        g.turn(clay, x, 0, [(0, 0.141), (0.321, 0.203), (0.346, 0.209), (0.374, 0.208)], 16)
        g.turn(teak, x, 0, [(0.376, 0.176), (0.379, 0.176)], 16)
        for j in range(19):
            a = j * 2.397
            h = 0.644 + 0.327 * sin(j * 0.093) + 0.138 * cos(j * 4.31)
            p = Vector((x + 0.22 * cos(a), 0.236 * sin(a), h))
            g.rod(vine, (x, 0, 0.379), p, 0.009, 5)
            g.ell(leaf[(j + i) % 4], p.x, p.y, p.z - 0.149, 0.046, 0.053, 0.119, 5)
            for k in range(6):
                u = p + Vector((0.038 * cos(k * pi / 3), 0.042 * sin(k * pi / 3), 0.014))
                g.ell((pink, sun, trim)[i], *u, 0.029, 0.029, 0.028, 5)
            g.ell(sun, *p, 0.028, 0.028, 0.029, 5)
