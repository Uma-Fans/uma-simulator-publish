"""Lunch in the garden lodges.

The east café uses the same local axes as commons. The refectory and the
curved window bays use world coordinates. Each setting is one linked mesh."""

from math import cos, pi, sin, tau

from craft import Mesh, gold, instance, ivory, lamp, oak, sage, teak
from dining import commons
from dining.kitchens import pass_counter, production
from dining.seating import vase, west_meals, window_seats
from dining.settings import (
    ash,
    bronze,
    china,
    cream,
    cup,
    enamel,
    green,
    lacquer,
    peach,
    plum,
    red,
    saucer,
    silver,
    soft,
    timber,
    west,
)
from dining.trays import east_meals
from joinery import Form
from teaching.rooms import steel, text

east_meals()
west_meals()
window_seats()
production()
pass_counter()


def afternoon_tea():
    """Tea urns, room for the day's cups, and a three-tier fruit tart stand."""
    g = Form()
    g.box(teak, 0, 0, 0.041, 3.174, 0.619, 0.082)
    g.box(teak, 0, 0, 0.441, 3.296, 0.681, 0.857)
    for j in range(6):
        x = (j - 2.5) * 0.54
        g.box(ash, x, -0.345, 0.453, 0.533, 0.047, 0.757)
        g.box(oak, x, -0.371, 0.45, 0.45, 0.032, 0.669)
        g.box(teak, x, -0.39, 0.45, 0.384, 0.015, 0.6)
        g.rod(gold, (x, -0.378, 0.762), (x, -0.423, 0.762), 0.011, 8)
        g.ell(gold, x, -0.426, 0.762, 0.021, 0.021, 0.021, 9)
    soft(g, oak, 0, 0, 3.477, 0.863, 0.065, [(0.836, 0.024), (0.866, 0), (0.884, 0)])
    soft(g, ivory, 0, 0, 3.496, 0.879, 0.068, [(0.883, 0.008), (0.894, 0), (0.926, 0), (0.935, 0.004), (0.94, 0.014)])
    for i in (-1, 1):
        x = i * 0.245
        colour = lacquer if i < 0 else green
        g.turn(teak, x, 0.093, [(0.94, 0.159), (0.982, 0.164), (0.99, 0.153), (1.118, 0.115), (1.16, 0.156)])
        g.turn(silver, x, 0.093, [(1.159, 0.163), (1.188, 0.176), (1.571, 0.174), (1.591, 0.167), (1.617, 0.122)])
        g.turn(enamel, x, 0.093, [(1.587, 0.181), (1.599, 0.181), (1.621, 0.116), (1.634, 0.031), (1.667, 0.03)])
        g.turn(colour, x, 0.093, [(1.514, 0.175), (1.562, 0.176)], flat_caps=True)
        for z in (1.514, 1.562):
            g.turn(gold, x, 0.093, [(z - 0.003, 0.177), (z + 0.003, 0.177)], flat_caps=True)
        g.turn(gold, x, 0.093, [(1.663, 0.034), (1.67, 0.036), (1.676, 0.031)], flat_caps=True)
        g.rod(steel, (x, -0.056, 1.231), (x, -0.169, 1.231), 0.025)
        g.turn(enamel, x, -0.169, [(1.178, 0.018), (1.265, 0.023), (1.276, 0.017)])
        g.rod(enamel, (x, -0.169, 1.266), (x, -0.189, 1.341), 0.011, 10, 0.008)
        g.rounded(colour, x, -0.194, 1.346, 0.071, 0.036, 0.023, 0.016, 0.007, 3)
        g.rounded(steel, x, -0.236, 0.9505, 0.267, 0.198, 0.021, 0.022, 0.004, 3)
        for j in range(8):
            g.box(enamel, x + (j - 3.5) * 0.027, -0.24, 0.963, 0.013, 0.145, 0.003)
        cup(g, china, x, -0.181, 0.964, 0.051, 0.093, True)
    for i in range(12):
        x = 0.578 + (i % 4) * 0.131
        y = (i // 4 - 1) * 0.146
        saucer(g, x, y, 0.94, 0.064)
        cup(g, china, x, y, 0.95, 0.05, 0.084, True)
    x = -0.894
    g.turn(gold, x, 0, [(0.94, 0.135), (0.975, 0.134), (0.99, 0.019), (1.613, 0.011), (1.644, 0.025)])
    for i in range(3):
        z = 1.011 + i * 0.203
        r = 0.31 - i * 0.059
        saucer(g, x, 0, z, r)
        n = 11 - 2 * i
        for j in range(n):
            a = tau * j / n
            u = x + (r - 0.082) * cos(a)
            v = (r - 0.082) * sin(a)
            g.turn(timber, u, v, [(z + 0.012, 0.03), (z + 0.017, 0.04), (z + 0.045, 0.047)], 14)
            g.ell(cream, u, v, z + 0.047, 0.04, 0.04, 0.021, 8)
            for k in range(3):
                a = tau * k / 3
                g.ell(
                    (red, plum, peach)[i],
                    u + 0.017 * cos(a),
                    v + 0.016 * sin(a),
                    z + 0.068,
                    0.015,
                    0.014,
                    0.016,
                    7,
                )
    for x in (-1.47, 1.456):
        vase(g, x, 0.066, 0.94, 1.04)
    title = "Tea room   /   tarts and twin urns"
    bar = g.finish(title, west, (-51, 49.192, 0.12), pi)
    instance(bar, title, (54.343, 83.086, 0.12), 0, commons.kitchen)
    for pos, rot, target in (((-51, 49.56, 2.312), pi, west), ((54.343, 82.705, 2.312), 0, commons.kitchen)):
        g = Mesh()
        g.box(teak, 0, 0, 0, 2.024, 0.062, 0.354)
        g.box(green, 0, -0.036, 0, 1.966, 0.014, 0.301)
        for s in (-1, 1):
            g.rod(bronze, (0.742 * s, 0, 0.149), (0.742 * s, 0, 1.932), 0.009)
            g.turn(bronze, 0.742 * s, 0, [(1.907, 0.014), (1.922, 0.048), (1.931, 0.051)], 12)
        g.finish("Tea room   /   hanging sign", target, pos, rot, 0.006)
        x, y, z = pos
        text(target, "T E A    &    P A T I S S E R I E", (x, y - 0.049 * cos(rot), z), rot, 0.109, cream)
        lamp("Tea room   /   opal wash", target, (x, y, 2.042), 21, 44, (1, 0.886, 0.759), 0.889, "AREA")


def refectory_trim():
    g = Mesh()
    for side in (-1, 1):
        x = -51 + side * 5.47
        for y in (49.01, 54, 60, 66, 72, 78, 82.92):
            g.box(teak, x, y, 2.273, 0.237, 0.235, 3.92)
            for z, w, h, m in (
                (0.427, 0.302, 0.59, oak),
                (0.725, 0.338, 0.061, teak),
                (3.755, 0.284, 0.171, oak),
                (3.861, 0.361, 0.066, teak),
            ):
                g.box(m, x, y, z, w, w, h)
        for a, b in ((48.5, 61.8), (64.2, 72.78), (77.25, 83.64)) if side > 0 else ((48.5, 83.64),):
            g.box(sage, x + side * 0.11, (a + b) / 2, 0.32, 0.052, b - a - 0.012, 0.387)
            g.box(teak, x + side * 0.095, (a + b) / 2, 0.181, 0.085, b - a, 0.115)
    for y in (49.01, 54, 60, 66, 72, 78):
        g.box(teak, -51, y, 4.087, 11.093, 0.247, 0.209)
        g.box(ash, -51, y, 3.969, 11.082, 0.185, 0.056)
    for x in (-53.28, -48.72):
        g.box(oak, x, 64.442, 4.17, 0.177, 30.736, 0.151)
        for j in range(7):
            g.turn(bronze, x, 53.11 + j * 3.77, [(4.006, 0.042), (4.061, 0.118), (4.103, 0.112)], 18)
    g.finish("Refectory   /   wall posts and tie beams", west, bevel=0.006)


afternoon_tea()
refectory_trim()

DISTRICT_VIEWS = [
    ("bakery", "Bread ovens and pastry bench", (54.362, 54.943, 2.029), (55.987, 52.479, 1.648), 24),
    ("service", "Lunch specials at the counter", (-49.3, 76.594, 1.749), (-51.12, 80.67, 1.891), 18.5),
    ("teishoku", "Salmon set with rice and miso", (-54.256, 74.935, 1.418), (-54.425, 75.42, 0.933), 37),
    ("oriel", "Lunch by the garden windows", (-45.19, 76.09, 1.633), (-42.12, 73.13, 1.287), 19),
    ("salon", "Overlooking the stump garden", (42.177, 76.354, 1.535), (45.247, 73.917, 1.358), 20),
]
