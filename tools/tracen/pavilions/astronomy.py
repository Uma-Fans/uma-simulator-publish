"""Telescope, orrery and planetarium fittings."""

from math import cos, pi, sin, tau
from random import Random

from craft import bronze, gold, iron, ivory, shade, sill, teak, trim
from joinery import ash, chrome
from mathutils import Vector
from pavilions import west_fixtures as f
from pavilions.structure import screen, slate, terra, turquoise, twilight
from teaching import reading_room


def refractor(g):
    """A brass telescope on a height-adjustable wooden tripod."""
    for i in range(3):
        a = i * tau / 3 + 0.384
        v = Vector((cos(a), sin(a), 0))
        g.rod(ash, v * 0.641 + Vector((0, 0, 0.018)), v * 0.094 + Vector((0, 0, 1.079)), 0.024, 8, 0.049)
        g.rod(bronze, Vector((0, 0, 0.574)), v * 0.365 + Vector((0, 0, 0.574)), 0.009)
        g.rod(iron, v * 0.635 + Vector((0, 0, 0.01)), v * 0.606 + Vector((0, 0, 0.087)), 0.03, 8)
    g.turn(iron, 0, 0, [(1.02, 0.148), (1.078, 0.171), (1.113, 0.094), (1.283, 0.082)], 18)
    g.turn(bronze, 0, 0, [(1.087, 0.161), (1.101, 0.161)], 18)
    for j in range(32):
        a = tau * j / 32
        g.box(gold, 0.158 * cos(a), 0.158 * sin(a), 1.097, 0.021, 0.011, 0.023, a)
    g.rod(bronze, (0, 0, 1.161), (0.019, -0.267, 1.048), 0.013)
    g.ell(f.ebony, 0.019, -0.282, 1.041, 0.026, 0.049, 0.029, 12)
    axis = Vector((0.78, 0.022, 0.621)).normalized()
    p = Vector((0, 0, 1.334))
    for m, a, b, r in (
        (trim, -0.465, 0.843, 0.113),
        (f.ebony, 0.826, 0.911, 0.139),
        (screen, 0.908, 0.914, 0.121),
        (bronze, 0.911, 0.921, 0.127),
        (screen, 0.919, 0.923, 0.12),
        (iron, -0.493, -0.441, 0.121),
        (chrome, -0.68, -0.487, 0.061),
        (iron, -0.727, -0.67, 0.047),
        (bronze, -0.687, -0.666, 0.053),
    ):
        g.rod(m, p + a * axis, p + b * axis, r, 28)
    for t in (-0.331, -0.064, 0.091, 0.661):
        g.rod(bronze, p + t * axis, p + (t + 0.035) * axis, 0.121, 22)
    sep = Vector((-0.021, -0.146, 0.073))
    g.rod(sill, p + axis * (-0.365) + sep, p + axis * 0.029 + sep, 0.032, 14)
    # Drawtube, focus spindle, paired knurled wheels and a finder objective.
    g.rod(iron, p + axis * 0.027 + sep, p + axis * 0.043 + sep, 0.037, 16)
    g.rod(screen, p + axis * 0.042 + sep, p + axis * 0.045 + sep, 0.029, 16)
    knob_center = p - axis * 0.563
    support = Vector((0, 1, 0))
    g.rod(chrome, knob_center - support * 0.106, knob_center + support * 0.106, 0.011, 10)
    for s in (-1, 1):
        g.rod(bronze, knob_center + support * s * 0.083, knob_center + support * s * 0.109, 0.046, 20)
        for j in range(20):
            a = j * tau / 20
            q = knob_center + Vector((0.046 * cos(a), 0.096 * s, 0.046 * sin(a)))
            g.rod(gold, q - support * 0.012, q + support * 0.012, 0.003, 5)
        g.rod(iron, knob_center + support * s * 0.108, knob_center + support * s * 0.113, 0.026, 16)
    for t in (-0.278, -0.082):
        g.rod(bronze, p + t * axis, p + t * axis + sep, 0.013, 8)


def orrery(g):
    g.turn(teak, 0, 0, [(0, 0.296), (0.034, 0.312), (0.068, 0.286)], 32)
    g.turn(gold, 0, 0, [(0.067, 0.028), (0.447, 0.028)], 12)
    g.ell(twilight, 0, 0, 0.456, 0.122, 0.122, 0.122, 18)
    # A stack of brass sleeves keeps the eight armatures at different heights.
    for i, tint in enumerate([shade, f.sun, f.blue, terra, f.peach, ivory, turquoise, f.blue]):
        r = 0.189 + i * 0.073
        z = 0.103 + 0.029 * i
        g.turn(gold, 0, 0, [(z - 0.013, 0.036), (z - 0.01, 0.041), (z + 0.01, 0.041), (z + 0.013, 0.036)], 14)
        a = i * 2.395
        x, y = r * cos(a), r * sin(a)
        g.rod(bronze, (0, 0, z), (x, y, z), 0.007)
        g.rod(bronze, (x, y, z), (x, y, 0.462), 0.004, 8)
        size = [0.018, 0.032, 0.042, 0.027, 0.073, 0.055, 0.043, 0.041][i]
        g.ell(tint, x, y, 0.469, size, size, size, 12)
        if i == 2:
            g.rod(bronze, (x, y, 0.403), (x - 0.068, y + 0.069, 0.403), 0.002, 7)
            g.rod(bronze, (x - 0.068, y + 0.069, 0.403), (x - 0.068, y + 0.069, 0.478), 0.002, 7)
            g.ell(shade, x - 0.068, y + 0.069, 0.481, 0.011, 0.011, 0.011, 8)
        if i == 4:
            for d in (-0.044, -0.031, -0.012, 0.014, 0.025, 0.04):
                r = (size**2 - d * d) ** 0.5
                g.turn(terra if d < 0 else ivory, x, y, [(0.466 + d, r), (0.472 + d, r)], 28)
        if i == 5:
            for r in (0.084, 0.098):
                # Separate annuli leave the space around the globe visible.
                rings = [
                    [
                        (
                            x + v * cos(j * tau / 48),
                            y + v * sin(j * tau / 48),
                            0.469 + 0.29 * v * sin(j * tau / 48) + h,
                        )
                        for j in range(48)
                    ]
                    for v, h in [(r - 0.005, -0.001), (r + 0.005, -0.001), (r + 0.005, 0.001), (r - 0.005, 0.001)]
                ]
                g.add(
                    gold,
                    [p for ring in rings for p in ring],
                    [
                        (48 * k + j, 48 * k + (j + 1) % 48, 48 * ((k + 1) % 4) + (j + 1) % 48, 48 * ((k + 1) % 4) + j)
                        for k in range(4)
                        for j in range(48)
                    ],
                )
            g.rod(bronze, (x - 0.1, y, 0.469), (x + 0.1, y, 0.469), 0.002, 6)


def planetarium(g):
    """Etched sky chart, declination circles and graduated brass rim."""
    g.rod(teak, (0, 0.022, 0), (0, -0.033, 0), 0.724, 72)
    g.rod(slate, (0, -0.032, 0), (0, -0.045, 0), 0.701, 72)
    for i in range(5):
        g.arch(bronze, 0, -0.047, 0, 0.137 * (i + 1), 0.137 * (i + 1), 0.004, 0.003, 72, 0, tau)
    for i in range(72):
        a = i * tau / 72
        r = 0.071 if i % 6 == 0 else 0.652
        g.rod(gold, (r * cos(a), -0.05, r * sin(a)), (0.687 * cos(a), -0.05, 0.687 * sin(a)), 0.0021, 5)
    rng = Random(115)
    for i in range(131):
        a = rng.uniform(0, tau)
        r = 0.633 * rng.random() ** 0.5
        x, z = r * cos(a), r * sin(a)
        g.rod(trim, (x, -0.052, z), (x, -0.058, z), rng.uniform(0.003, 0.012), 6)


def celestial_rim(g):
    # Engraved month names, index marks and engraved concentric rings.
    g.turn(bronze, 0, 0, [(0.005, 0.322), (0.032, 0.322), (0.054, 0.303)], 44)
    for r in (0.294, 0.258, 0.204):
        g.turn(gold, 0, 0, [(0.064, r), (0.0688, r + 0.003), (0.0688, r - 0.002), (0.064, r - 0.005)], 64)
    for j in range(60):
        a = j * tau / 60
        g.box(gold, 0.273 * cos(a), 0.273 * sin(a), 0.0691, 0.031 if j % 5 == 0 else 0.021, 0.0026, 0.001, a)
    for i, month in enumerate(["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]):
        a = i * 2 * pi / 12
        reading_room._type(
            g,
            f.canvas,
            month,
            (0.234 * sin(a), -0.234 * cos(a), 0.0692),
            0.017,
            (cos(a), sin(a), 0),
            (-sin(a), cos(a), 0),
        )
