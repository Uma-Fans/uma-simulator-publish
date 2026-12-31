"""Joinery and local placement for the courtyard wings and the outdoor workshops."""

from math import cos, pi, sin, tau
from random import Random

from craft import (
    collection,
    gold,
    instance,
    iron,
    lamp,
    mat,
    teak,
)
from joinery import Form, brass, ink, paper, veneer, walnut
from teaching.teaching_wall import _Letterpress

honey = veneer("Workshop • oiled cherry", 0, ("61351f", "a66439", "cd955e"))
birch = veneer("Workshop • silver birch", 0, ("a86535", "d69f64", "f2d29b"))
pecan = veneer("Workshop • coffee oak", 0, ("321d1a", "5d3327", "89503b"))
biscuit = mat("Workshop • bone china", "f6f2df", 0.21)
spruce = mat("Workshop • bottle green", "225342", 0.4)
mint = mat("Workshop • pea lacquer", "7fa769", 0.34, grain=5, other="94b77a", bump=0.00021)
fern = mat("Workshop • ivy", "497635", 0.52, grain=8, other="7cb35c", bump=0.001)
lemon = mat("Workshop • lemon enamel", "f2bf43", 0.46)
rose = mat("Workshop • strawberry red", "be4133", 0.44)
navy = mat("Workshop • blue slate", "293e51", 0.39)
aqua = mat("Workshop • glacial blue", "61b8bc", 0.38)
terracotta = mat("Workshop • fine clay", "c6774a", 0.62, grain=80, other="a95837", bump=0.0004)
lilac = mat("Workshop • mauve", "ab86af", 0.57)
vellum = mat("Workshop • tea paper", "e9d2a4", 0.74)
bright = mat("Workshop • warm diffusor", "fff7df", 0.28, glow=3, night=4)
graphite = mat("Workshop • charcoal", "22272d", 0.52)
porcelain = mat("Workshop • service enamel", "e8eceb", 0.29)
zinc = mat("Workshop • brushed alloy", "b1b6b3", 0.31, 0.61, grain=160, other="9da4aa", bump=0.00013)
canvas = mat("Workshop • book cloth", "245565", 0.72, grain=311, other="276c72", bump=0.0003)
pearl = mat("Workshop • washed linen", "ebece3", 0.86, grain=340, other="fff6ed", bump=0.00023)
palette = (spruce, navy, rose, birch, aqua, vellum, lilac, lemon, terracotta, canvas, mint, porcelain)
press = None
library = {}


def close():
    global press
    if press:
        press.close()
        press = None


class Detail(Form):
    """Components face local -Y. Letters and painted lines lie on their surfaces."""

    def sign(self, m, string, x, y, z, w, h=None):
        global press
        if press is None:
            press = _Letterpress()
        press.imprint(self, m, string, x, -y, z, w, h, face="en" if string.isascii() else "jp")

    def face(self, m, x, y, z, w, h, d=0.025, r=0.025):
        k = len(self.v)
        self.rounded(m, 0, 0, 0, w, h, d, r, min(0.006, d * 0.2), 3)
        self.transform(k, lambda a, b, c: (x + a, y - c, z + b))

    def spin(self, k, x, y, z, a):
        ca, sa = cos(a), sin(a)
        self.transform(k, lambda u, v, w: (x + u * ca - v * sa, y + v * ca + u * sa, z + w))

    def handle(self, m, x, y, z, w=0.155):
        self.pipe(
            m,
            [
                (x + u * w, y + v, z)
                for u, v in [
                    (-0.5, 0),
                    (-0.5, -0.024),
                    (-0.42, -0.038),
                    (0.42, -0.038),
                    (0.5, -0.024),
                    (0.5, 0),
                ]
            ],
            0.0075,
            8,
        )

    def inside(self, m, x, y, z, w, h):
        self.box(m, x, y, z, w, 0.019, h)
        for s in (-1, 1):
            self.box(m, x + s * (w - 0.038) * 0.5, y - 0.016, z, 0.036, 0.025, h)
            self.box(m, x, y - 0.016, z + s * (h - 0.04) * 0.5, w - 0.07, 0.025, 0.039)


class Site:
    def __init__(self, parent, name, p=(0, 0, 0), a=0):
        self.coll = collection(name, parent)
        self.p, self.a = p, a
        self.name = name

    def point(self, x=0, y=0, z=0):
        return (
            self.p[0] + x * cos(self.a) - y * sin(self.a),
            self.p[1] + y * cos(self.a) + x * sin(self.a),
            self.p[2] + z,
        )

    def place(self, name, make, x=0, y=0, z=0, a=0, key=None, bevel=0):
        location = self.point(x, y, z)
        if key is not None and key in library:
            return instance(library[key], name, location, self.a + a, self.coll)
        form = make() if callable(make) else make
        obj = form.finish(name, self.coll, location, self.a + a, bevel=bevel)
        if key is not None:
            library[key] = obj
        return obj

    def light(self, x, y, z, power, width=1.66, rgb=(1, 0.945, 0.878), night=None, tilt=0, yaw=0):
        ob = lamp(
            self.name + "   /   light",
            self.coll,
            self.point(x, y, z),
            power,
            power * 0.37 if night is None else night,
            rgb,
            width,
            "AREA",
        )
        ob.rotation_euler = (tilt, 0, self.a + yaw)
        return ob

    def view(self, key, label, eye, target, lens=27, shift=0):
        return (key, label, self.point(*eye), self.point(*target), lens, shift)


def planter(n=0):
    g = Detail()
    r = Random(261 + n)
    g.turn(
        biscuit,
        0,
        0,
        [
            (0.005, 0.175),
            (0.026, 0.201),
            (0.061, 0.197),
            (0.384, 0.247),
            (0.397, 0.266),
            (0.441, 0.268),
            (0.445, 0.231),
            (0.404, 0.221),
        ],
        28,
    )
    g.turn(brass, 0, 0, [(0.37, 0.246), (0.386, 0.25)], 28)
    g.turn(teak, 0, 0, [(0.408, 0.224), (0.417, 0.23)], 24)
    for i in range(33):
        a = 2.4 * i
        h = r.uniform(0.42, 1.16) * (1 - i * 0.012)
        d = 0.25 + r.random() * 0.345
        k = len(g.v)
        verts = []
        for j in range(10):
            t = j / 9
            w = 0.004 + 0.076 * sin(pi * t) ** 0.77
            x = 0.069 + d * t * t
            z = 0.404 + h * (sin(t * 1.96) - 0.226 * t**5)
            for s in (-1, 0, 1):
                verts.append(
                    (x + 0.016 * s * s, s * w + 0.03 * cos(i + t * 4), z + 0.037 * s * s * sin(pi * t))
                )
        g.add(
            (spruce, fern, fern, mint)[i % 4],
            verts,
            [(q, q + 1, q + 4, q + 3) for j in range(9) for q in (3 * j, 3 * j + 1)],
            True,
        )
        if i % 3 == 0:
            g.pipe(fern, verts[1::3], 0.0035, 5)
        g.spin(k, 0, 0, 0, a)
    return g


def cabinet(w=1.8, d=0.61, h=0.905, finish=honey, n=3, drawers=False, top=birch, *, foot_z=0):
    g = Detail()
    g.box(pecan, 0, 0, 0.069 + foot_z / 2, w - 0.11, d - 0.12, 0.138 - foot_z)
    g.box(walnut, 0, 0.026, (h + 0.071) * 0.5, w - 0.039, d - 0.067, h - 0.176)
    for side in [-1, 1]:
        g.box(finish, side * (w * 0.5 - 0.025), 0.018, h * 0.52, 0.039, d - 0.061, h - 0.161)
    g.rounded(top, 0, -0.024, h - 0.031, w + 0.039, d + 0.074, 0.062, 0.018, 0.006)
    parts = 3 if drawers else 1
    for i in range(n):
        x = (i - (n - 1) / 2) * (w - 0.109) / n
        wd = (w - 0.109) / n - 0.012
        ht = (h - 0.192) / parts
        for j in range(parts):
            z = 0.111 + ht * (j + 0.5)
            g.inside(finish, x, -d * 0.5 + 0.009, z, wd, ht - 0.01)
            g.handle(brass, x, -d * 0.5 - 0.02, z + ht * 0.22, min(wd * 0.5, 0.16))
    return g


def case(w=1.6, h=2.12, n=5, mode="books", seed=1):
    g = Detail()
    r = Random(134 + seed)
    g.box(pecan, 0, 0.191, h * 0.5, w, 0.027, h)
    for s in [-1, 1]:
        g.box(honey, s * (w - 0.049) / 2, 0, h * 0.5, 0.049, 0.428, h)
    g.box(walnut, 0, 0, 0.066, w - 0.05, 0.403, 0.132)
    g.box(honey, 0, 0, h + 0.028, w + 0.041, 0.456, 0.056)
    step = (h - 0.15) / n
    for j in range(n):
        z = 0.151 + j * step
        g.box(birch, 0, 0, z - 0.016, w - 0.089, 0.42, 0.032)
        g.box(honey, 0, -0.216, z - 0.018, w - 0.069, 0.018, 0.047)
        x = -w * 0.5 + 0.07
        if mode == "files" or (mode == "archive" and j < 2):
            nbox = round(w / 0.41)
            wt = (w - 0.16) / nbox
            for i in range(nbox):
                u = x + (i + 0.5) * wt
                ht = step * r.uniform(0.59, 0.81)
                g.box(
                    (vellum, terracotta, canvas)[(i + j + seed) % 3],
                    u,
                    -0.009,
                    z + ht * 0.5,
                    wt - 0.018,
                    0.348,
                    ht,
                )
                g.box(birch, u, -0.009, z + ht - 0.017, wt - 0.006, 0.36, 0.034)
                g.box(brass, u, -0.189, z + ht * 0.59, 0.173, 0.008, 0.085)
                g.box(paper, u, -0.194, z + ht * 0.59, 0.15, 0.004, 0.066)
                for k in range(3):
                    g.box(ink, u, -0.197, z + ht * 0.61 - 0.012 * k, r.uniform(0.054, 0.119), 0.001, 0.003)
                g.box(iron, u, -0.185, z + 0.058, 0.109, 0.014, 0.026)
            continue
        while x < w * 0.5 - 0.153:
            thick = r.uniform(0.029, 0.072)
            height = (step - 0.051) * r.uniform(0.58, 0.96)
            y = r.uniform(-0.186, -0.142)
            m = r.choice(palette)
            g.box(m, x + thick * 0.5, y + 0.126, z + height * 0.5, thick - 0.002, 0.252, height)
            g.box(paper, x + thick * 0.5, y + 0.141, z + height - 0.001, thick - 0.01, 0.211, 0.003)
            for v in (0.021, 0.036, height - 0.028):
                g.box(gold, x + thick * 0.5, y - 0.001, z + v, thick - 0.009, 0.003, 0.004)
            if r.random() > 0.34:
                g.box(vellum, x + thick * 0.5, y - 0.002, z + height * 0.595, thick * 0.72, 0.002, 0.059)
                g.box(ink, x + thick * 0.5, y - 0.004, z + height * 0.61, thick * 0.56, 0.002, 0.005)
            x += thick
    return g


def trestle(w=1.86, d=0.856, h=0.768, *, foot_z=0):
    g = Detail()
    g.rounded(birch, 0, 0, h - 0.034, w, d, 0.068, 0.032, 0.01)
    for s in [-1, 1]:
        x = s * (w / 2 - 0.203)
        g.box(honey, x, 0, h - 0.105, 0.149, d - 0.057, 0.087)
        for q in [-1, 1]:
            g.rod(
                pecan,
                (x + 0.087 * s, q * (d / 2 - 0.062), 0.016),
                (x, q * d * 0.238, h - 0.107),
                0.037,
                8,
                0.05,
                flat_caps=True,
                foot_z=foot_z,
            )
        g.box(honey, x + 0.037 * s, 0, 0.265, 0.074, d - 0.231, 0.086)
    g.box(pecan, 0, 0, 0.282, w - 0.216, 0.069, 0.085)
    return g


def stool():
    g = Detail()
    g.turn(honey, 0, 0, [(0.403, 0.175), (0.408, 0.205), (0.446, 0.218), (0.454, 0.203)], 24)
    g.turn(
        canvas, 0, 0, [(0.449, 0.201), (0.46, 0.214), (0.503, 0.202), (0.517, 0.173), (0.524, 0.066)], 24
    )
    for i in range(4):
        x, y = cos(i * pi / 2 + 0.79), sin(i * pi / 2 + 0.79)
        g.rod(walnut, (0.231 * x, 0.231 * y, 0.008), (0.141 * x, 0.141 * y, 0.419), 0.019, 10, 0.031)
        g.rod(iron, (0.231 * x, 0.231 * y, 0), (0.231 * x, 0.231 * y, 0.024), 0.021)
    g.pipe(
        brass, [(0.197 * cos(i * pi / 18), 0.197 * sin(i * pi / 18), 0.173) for i in range(37)], 0.009, 7
    )
    return g


def seat(width=1.95, fabric=canvas, *, foot_z=0):
    g = Detail()
    for x in [-width * 0.418, width * 0.418]:
        for y in [-0.298, 0.298]:
            g.turn(pecan, x, y, [(foot_z, 0.034), (0.025, 0.036), (0.18, 0.05)], 10)
    g.rounded(walnut, 0, 0, 0.207, width, 0.836, 0.139, 0.074, 0.021)
    g.rounded(fabric, 0, 0.329, 0.58, width - 0.073, 0.203, 0.837, 0.069, 0.059)
    for s in [-1, 1]:
        x = s * (width / 2 - 0.096)
        g.rounded(fabric, x, -0.044, 0.452, 0.187, 0.831, 0.446, 0.069, 0.061)
        g.rounded(honey, x, -0.055, 0.682, 0.186, 0.804, 0.029, 0.07, 0.009)
    n = round((width - 0.27) / 0.68)
    for i in range(n):
        w = (width - 0.399) / n
        x = w * (i - (n - 1) / 2)
        g.rounded(fabric, x, -0.115, 0.384, w - 0.009, 0.692, 0.231, 0.063, 0.063)
        g.rounded(fabric, x, 0.224, 0.715, w - 0.019, 0.185, 0.49, 0.062, 0.073)
        g.pipe(
            pecan,
            [
                (x - w * 0.44, -0.45, 0.458),
                (x - w * 0.38, -0.464, 0.461),
                (x + w * 0.38, -0.464, 0.461),
                (x + w * 0.44, -0.45, 0.458),
            ],
            0.0037,
            6,
        )
        for s in [-1, 1]:
            g.ell(ink, x + s * w * 0.226, 0.127, 0.781, 0.017, 0.008, 0.017, 6)
    return g


def task_lamp():
    g = Detail()
    # Spun base, brass bead, and a push switch on the sloped shoulder.
    open_ends = (False, False)
    g.turn(spruce, 0, 0, [(0, 0.139), (0.009, 0.144)], flat_caps=True, caps=(True, False))
    g.turn(brass, 0, 0, [(0.009, 0.144), (0.012, 0.145), (0.017, 0.144)], caps=open_ends)
    g.turn(
        spruce, 0, 0, [(0.017, 0.144), (0.031, 0.137), (0.052, 0.067), (0.072, 0.041)],
        flat_caps=True, caps=(False, True),
    )
    g.turn(brass, 0.044, -0.088, [(0.035, 0.014), (0.048, 0.014), (0.051, 0.012)], 12, flat_caps=True)
    g.turn(spruce, 0.044, -0.088, [(0.051, 0.008), (0.058, 0.008), (0.06, 0.006)], 12, flat_caps=True)
    # Land the upper arm on a pivot at the neck, clear of the shade.
    joints = [(0, 0.123), (-0.132, 0.332), (0.046, 0.525)]
    g.pipe(brass, [(0, 0, 0.055), *((x, 0, z) for x, z in joints)], 0.011, 10)
    for x, z in joints:
        g.rod(spruce, (x, -0.019, z), (x, 0.019, z), 0.022, 14, flat_caps=True)
        for s in (-1, 1):
            g.rod(brass, (x, s * 0.019, z), (x, s * 0.023, z), 0.011, 10, 0.008, flat_caps=True)
    g.turn(
        spruce, 0.113, 0, [(0.398, 0.14), (0.41, 0.137), (0.495, 0.065), (0.513, 0.053), (0.544, 0.046)],
        32, flat_caps=True, caps=(False, True),
    )
    g.turn(brass, 0.113, 0, [(0.383, 0.122), (0.383, 0.136), (0.389, 0.14), (0.398, 0.14)], 32, caps=open_ends)
    g.turn(bright, 0.113, 0, [(0.378, 0.117), (0.383, 0.122)], 32, flat_caps=True, caps=(True, False))
    return g


def ceiling():
    g = Detail()
    g.turn(iron, 0, 0, [(3.998, 0.047), (4.043, 0.12), (4.131, 0.133)])
    g.rod(brass, (0, 0, 3.44), (0, 0, 4.066), 0.013)
    g.turn(
        spruce,
        0,
        0,
        [(3.377, 0.295), (3.388, 0.303), (3.433, 0.284), (3.481, 0.221), (3.537, 0.084), (3.622, 0.069)],
        flat_caps=True, caps=(False, True),
    )
    # The diffuser used to end 1 mm below the spun rim. Roll the gold
    # return right onto its perimeter, with no full discs inside the lamp.
    g.turn(gold, 0, 0, [(3.359, 0.282), (3.36, 0.291), (3.365, 0.297), (3.377, 0.295)],
           caps=(False, False))
    g.turn(bright, 0, 0, [(3.311, 0.083), (3.335, 0.233), (3.359, 0.282)], caps=(True, False))
    return g


def art(seed=0, w=1.13, h=1.385):
    """Framed cut-paper hill landscapes, with a pair of letterpress margins."""
    g = Detail()
    g.box(pecan, 0, 0.036, 0, w, 0.072, h)
    g.box(brass, 0, -0.002, 0, w - 0.052, 0.009, h - 0.052)
    g.box(paper, 0, -0.008, 0, w - 0.072, 0.008, h - 0.072)
    r = Random(seed + 420)
    a, b = 0.38 * w, 0.355 * h
    g.box((aqua, vellum, navy, lilac)[seed % 4], 0, -0.015, 0, a * 2, 0.006, b * 2)
    g.rod(
        (lemon, rose, pearl)[seed % 3],
        (0.106 * w, -0.019, 0.147 * h),
        (0.106 * w, -0.021, 0.147 * h),
        min(w, h) * 0.116,
        36,
    )
    for i, m in enumerate((mint, fern, canvas, spruce, navy)):
        phase = r.random() * tau
        pts = [(-a, -b), (a, -b)] + [
            (
                a * (1 - j / 13),
                h * (-0.028 - 0.058 * i + 0.061 * sin(phase + 0.219 * j) + 0.017 * cos(j * 0.64 + phase)),
            )
            for j in range(27)
        ]
        g.polygon(m, pts, -0.023 - i * 0.003, 0.002)
    for i in range(3):
        g.box(ink, 0, -0.015, h * (-0.392 - i * 0.014), (0.279 - 0.057 * i) * w, 0.003, h * 0.004)
    return g
