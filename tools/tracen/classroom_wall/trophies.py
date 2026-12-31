"""Medals, cups and awards for the classroom display."""

from math import cos, pi, sin, tau

from classroom_wall.board import _postcard
from classroom_wall.profiles import (
    _angles,
    _band,
    _bezier,
    _curve,
    _octagon,
    blue,
    brass,
    chrome,
    crystal,
    edge,
    gilt,
    green,
    honey,
    indigo,
    ink,
    paper,
    ruby,
    shadow,
    stile,
    vermilion,
    walnut,
)
from craft import Mesh


def _horseshoe(g, x, y, z, r, material):
    g.arch(material, x, y, z, r, r, 0.245 * r, 0.274 * r, 26, pi, tau)
    for s in (-1, 1):
        g.box(material, x + 1.119 * r * s, y, z + 0.383 * r, 0.249 * r, 0.271 * r, 0.78 * r)
        g.box(material, x + 1.12 * r * s, y, z + 0.783 * r, 0.318 * r, 0.3 * r, 0.168 * r)
    for t in (pi + 0.215, pi + 0.58, pi + 0.92, 2 * pi - 0.215, 2 * pi - 0.58, 2 * pi - 0.92):
        px, pz = x + 1.134 * r * cos(t), z + 1.134 * r * sin(t)
        g.rod(honey, (px, y - 0.128 * r, pz), (px, y - 0.169 * r, pz), r * 0.055, 8)


def _loving_cup(g, press, x, y, z, h, metal, words, style="handles"):
    """The spun bowl, foot, ribs and cast handles share one centreline."""

    def lathe(material, profile):
        g.turn(material, x, y, [(z + h * v, h * r) for v, r in profile], 32, flat_caps=True)

    def neck(v, r, d, material):
        # The spun beads return into the cup wall. Closing them with full
        # discs both hid the bowl interior and cast shadows across the rim.
        profile = [(v - d, r - d), (v - 0.33 * d, r + d), (v + 0.33 * d, r + d), (v + d, r - d)]
        g.turn(material, x, y, [(z + h * a, h * b) for a, b in profile], 24, caps=(False, False))

    # Chamfer the plinth corners and cut a shadow rebate under the walnut.
    for material, low, high, w, d, taper in (
        (shadow, -0.001 / h, 0.024, 0.543, 0.462, 0.008),
        (walnut, 0.024, 0.12, 0.527, 0.453, 0.043),
        (brass, 0.12, 0.128, 0.489, 0.416, 0.007),
    ):
        rings = [
            [(x + u * h, y + v * h, z + dz * h) for u, v in _octagon(0, 0, w - t, d - t, 0.033)]
            for dz, t in ((low, 0), (high, taper))
        ]
        sides = [(i, (i + 1) % 8, (i + 1) % 8 + 8, i + 8) for i in range(8)]
        g.add(material, rings[0] + rings[1], sides + [tuple(reversed(range(8))), tuple(range(8, 16))])
    g.polygon(brass, _octagon(x, z + 0.077 * h, 0.329 * h, 0.078 * h, 0.014 * h), y - 0.219 * h, 0.02 * h)
    press.imprint(g, ink, words, x, -y + 0.23 * h, z + 0.076 * h, 0.222 * h, 0.049 * h)
    lathe(
        metal,
        [
            (0.124, 0.224),
            (0.15, 0.227),
            (0.173, 0.194),
            (0.179, 0.161),
            (0.221, 0.112),
            (0.348, 0.043),
            (0.383, 0.04),
            (0.406, 0.084),
            (0.444, 0.081),
        ],
    )
    for f, r in ((0.177, 0.159), (0.36, 0.049), (0.407, 0.077)):
        neck(f, r, 0.009, metal)
    if style == "slender":
        curve = [
            (0.431, 0.069),
            (0.45, 0.097),
            (0.473, 0.117),
            (0.51, 0.137),
            (0.553, 0.146),
            (0.613, 0.149),
            (0.754, 0.153),
            (0.857, 0.166),
            (0.924, 0.198),
            (0.969, 0.225),
            (0.99, 0.225),
            (1, 0.217),
            (0.967, 0.204),
            (0.904, 0.173),
            (0.841, 0.15),
            (0.74, 0.138),
            (0.53, 0.119),
            (0.456, 0.056),
        ]
        lathe(metal, curve)
        for t in _angles(22):
            pts = [
                (x + h * (r + 0.0008) * cos(t), y + h * (r + 0.0008) * sin(t), z + h * f)
                for f, r in curve[1:9]
            ]
            _curve(g, gilt, pts, h * 0.0038, 5)
        neck(0.957, 0.218, 0.008, gilt)
    else:
        curve = [
            (0.426, 0.072),
            (0.445, 0.111),
            (0.467, 0.157),
            (0.51, 0.195),
            (0.563, 0.247),
            (0.642, 0.288),
            (0.751, 0.309),
            (0.88, 0.311),
            (0.944, 0.334),
            (0.959, 0.321),
            (0.951, 0.3),
            (0.858, 0.287),
            (0.713, 0.271),
            (0.655, 0.25),
            (0.571, 0.213),
            (0.511, 0.138),
        ]
        lathe(metal, curve)
        neck(0.93, 0.326, 0.01, metal)
        neck(0.892, 0.315, 0.009, honey)
        neck(0.653, 0.293, 0.006, gilt)
        for s in (-1, 1):

            def point(u, v, side=s):
                return x + side * u * h, y, z + v * h

            path = _bezier(point(0.267, 0.616), point(0.518, 0.562), point(0.641, 1.077), point(0.316, 0.872))
            _curve(g, metal, path, h * 0.023, 9)
            for u, v in ((0.281, 0.609), (0.302, 0.861)):
                g.ell(metal, *point(u, v), 0.046 * h, 0.029 * h, 0.044 * h, 9)
        for t in _angles(19):
            g.ell(
                gilt,
                x + 0.298 * h * cos(t),
                y + 0.298 * h * sin(t),
                z + 0.671 * h,
                0.009 * h,
                0.009 * h,
                0.009 * h,
                5,
            )
    if style != "slender":
        g.rod(
            honey,
            (x, y - 0.304 * h, z + 0.775 * h),
            (x, y - 0.313 * h, z + 0.775 * h),
            h * 0.097,
            24,
            h * 0.094,
            flat_caps=True,
        )
        g.rod(
            metal,
            (x, y - 0.313 * h, z + 0.775 * h),
            (x, y - 0.317 * h, z + 0.775 * h),
            h * 0.087,
            24,
            flat_caps=True,
        )
        _horseshoe(g, x, y - 0.321 * h, z + 0.779 * h, 0.062 * h, gilt)


def _awards(press):
    g = Mesh()
    top = 1.601
    _loving_cup(g, press, 3.052, -0.346, top, 0.608, brass, "優勝", "slender")
    _loving_cup(g, press, 4.594, -0.38, top, 0.376, gilt, "団体")
    # A faceted blue glass prize with paired gilded horseshoes on the shoulder.
    x, y = 3.495, -0.372
    g.frustum(walnut, x, y, top - 0.001, top + 0.142, 0.283, 0.239, 0.209, 0.202)
    g.box(chrome, x, y, top + 0.147, 0.236, 0.223, 0.023)
    g.box(gilt, x, y - 0.116, top + 0.071, 0.163, 0.019, 0.088)
    press.imprint(g, ink, "敢闘賞", x, 0.499, top + 0.068, 0.126, 0.033)
    g.turn(
        crystal,
        x,
        y,
        [(top + 0.157, 0.063), (top + 0.37, 0.106), (top + 0.466, 0.126), (top + 0.487, 0.102)],
        8,
        phase=pi / 8,
        smooth=False,
    )
    g.turn(chrome, x, y, [(top + 0.151, 0.024), (top + 0.468, 0.052), (top + 0.482, 0.124)], 10)
    _horseshoe(g, x, y - 0.017, top + 0.571, 0.082, gilt)
    _horseshoe(g, x, y - 0.082, top + 0.561, 0.063, brass)
    # Carved commemorative plaque; a small posed landscape print sits below the crest.
    x = 4.047
    g.polygon(walnut, _octagon(x, 1.847, 0.533, 0.488, 0.016), -0.252, 0.061)
    _band(g, edge, x, 1.847, 0.523, 0.473, 0.297, 0.032, 0.035, cut=0.035)
    _band(g, honey, x, 1.847, 0.456, 0.411, 0.292, 0.016, 0.012, cut=0.024)
    g.box(stile, x, -0.289, 1.851, 0.42, 0.022, 0.365)
    _horseshoe(g, x, -0.309, 1.933, 0.108, brass)
    g.box(gilt, x, -0.303, 1.706, 0.304, 0.014, 0.085)
    press.imprint(g, ink, "トレセン学園", x, 0.311, 1.706, 0.252, 0.044)
    for s in (-1, 1):
        g.rod(walnut, (x + 0.179 * s, -0.222, 1.906), (x + 0.179 * s, -0.108, top), 0.019)
    # Display cases contain two bowls, red and ivory prize streamers, and a photograph.
    _loving_cup(g, press, 3.341, -0.308, 0.714, 0.617, gilt, "記念")
    _loving_cup(g, press, 4.218, -0.281, 0.714, 0.505, chrome, "優勝", "slender")
    for idx in range(4):
        path = []
        for j in range(17):
            t = j / 16
            x = 3.597 + 0.015 * idx + 0.052 * sin(t * 3.7 + idx * 0.32)
            y = -0.322 - 0.124 * t - 0.027 * idx + 0.023 * cos(t * 5 + idx)
            z = 1.262 - t * (0.333 + 0.041 * idx)
            path.append((x - 0.016, y, z))
            path.append((x + 0.016, y + 0.007, z + 0.003 + 0.022 * (j == 16)))
        g.add(
            ruby if idx % 2 else paper,
            path,
            [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(16)],
            True,
        )
    g.box(walnut, 4.536, -0.342, 0.831, 0.359, 0.027, 0.234)
    _band(g, gilt, 4.536, 0.831, 0.348, 0.216, 0.371, 0.022, 0.016)
    _postcard(g, 4.536, 0.361, 0.831, 0.316, 0.189, True)
    for i, c in enumerate((green, blue, indigo, vermilion)):
        g.box(c, 4.503 + i * 0.044, -0.196, 0.886, 0.042, 0.21, 0.343 - 0.015 * i)
    return g
