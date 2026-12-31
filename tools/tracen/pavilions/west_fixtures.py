"""Fixtures for the playing field, team terrace and west activity pavilions."""

from itertools import combinations
from math import atan2, cos, pi, sin, tau
from random import Random

from craft import (
    bronze,
    clear,
    collection,
    glazing,
    instance,
    iron,
    ivory,
    lamp,
    mat,
    navy,
    oak,
    sage,
    shade,
    sill,
    teak,
    trim,
)
from joinery import Form, ash, chrome, maple
from mathutils import Vector
from sports.vents import louver
from teaching import reading_room
from teaching.teaching_wall import _Letterpress

window = glazing("West • sea glass", "679aa9", 0.785)
glow = mat("West • frosted diffusers", "fff8e7", 0.22, glow=1.34, night=5.0)
pine = mat(
    "West • Douglas fir boards",
    "d8ab7a",
    0.42,
    grain=27,
    other="ac7048",
    coursing=(2.22, 0.167, "713f26", 0.0019, 0.331),
    floor=True,
    bump=0.003,
)
satin = mat("West • slate blue lacquer", "435171", 0.37, 0.1, grain=6, other="686b8a", bump=0.0002)
verdigris = mat("West • zinc roofing", "6b8796", 0.38, 0.275)
rubber = mat("West • black rubber", "1f2331", 0.81)
velvet = mat("West • ocean wool", "216371", 0.77, grain=324, other="4c949e", bump=0.00062)
straw = mat("West • rice straw", "d9d398", 0.74, grain=180, other="bebb6f", bump=0.00044)
moss = mat("West • tea green", "57754a", 0.4)
rose = mat("West • red lacquer", "c83338", 0.35)
orange = mat("West • tangerine", "ff731b", 0.31)
blue = mat("West • enamel blue", "3273ce", 0.38)
sun = mat("West • lemon", "fcca35", 0.36)
peach = mat("West • persimmon", "db7942")
blossom = mat("West • cherry", "ffc3c2", 0.91)
leaf = mat("West • laurel", "3d915d", 0.66)
canvas = mat("West • bleached cotton", "fcf3da", 0.81, grain=250, other="e9dcc6", bump=0.001)
ebony = mat("West • polished ebonite", "211c24", 0.22)
stock = {}
# A small set of durable printed signs is shared between rooms.
types = None


def label(g, m, t, x, y, z, h, w=None):
    global types
    if types is None:
        types = _Letterpress()
    if w is None:
        w = h * sum(0.66 if ord(c) < 128 else 1.06 for c in t)
    types.imprint(g, m, t, x, -y, z, w, h)


def finish_type():
    global types
    if types:
        types.close()
        types = None


class Site:
    """A room's local axes keep the same orientation as its parent building."""

    def __init__(self, parent, name, origin=(0, 0, 0), angle=0):
        self.c = collection(name, parent)
        self.origin = origin
        self.a = angle

    def p(self, x=0, y=0, z=0):
        u, v, w = self.origin
        return u + x * cos(self.a) - y * sin(self.a), v + y * cos(self.a) + x * sin(self.a), w + z

    def part(self, draw, x=0, y=0, z=0, a=0, *args, rounding=0, scale=1):
        name = draw.__name__.strip("_").replace("_", " ").capitalize()
        # The packed seat index uses the first object name for each shared mesh.
        # Foot and mount lengths affect the stock key, never the fixture label.
        if args and draw not in (slat_bench, strip_light):
            name += "   /   " + str(args[0])
        key = (draw, args, rounding)
        if key not in stock:
            g = Form()
            draw(g, *args)
            o = g.finish(name, self.c, self.p(x, y, z), self.a + a, rounding)
            stock[key] = o
        else:
            o = instance(stock[key], name, self.p(x, y, z), self.a + a, self.c)
        o.scale = (scale,) * 3
        return o

    def lit(self, x, y, z, power=160, *, mount=0.008):
        self.part(strip_light, x, y, z, 0, mount)
        lamp(
            "West   /   Diffuser",
            self.c,
            self.p(x, y, z - 0.126),
            power,
            power * 1.28,
            (1, 0.945, 0.84),
            1.85,
            "AREA",
        )

    def green(self, x, y, z=0, seed=0, scale=1):
        self.part(reading_room._plant, x, y, z, seed * 0.74, seed % 2, scale=scale)

    def work(self, x, y, z, a, j):
        self.part(reading_room._study, x, y, z, a, j % 3)

    def stool(self, x, y, z=0, a=0):
        self.part(reading_room._seat, x, y, z, a)


def strip_light(g, mount):
    for x in (-0.51, 0.51):
        g.box(sill, x, 0, mount * 0.5, 0.113, 0.195, mount)
    # Folded skirt around the two tubes. Keep the diffuser and light source fixed.
    profile = [(-0.1945, -0.064), (0.1945, -0.064), (0.1945, -0.051),
               (0.166, 0), (-0.166, 0), (-0.1945, -0.051)]
    g.skin(trim, [[(x, y, z) for y, z in profile] for x in (-0.8185, 0.8185)], smooth=False)
    for v in (-0.081, 0.081):
        g.rod(glow, (-0.768, v, -0.082), (0.768, v, -0.082), 0.031, 10)
        for s in (-1, 1):
            g.box(sill, 0.768 * s, v, -0.064, 0.044, 0.084, 0.093)


def wall(g, center, length, z, h, slots, m=ivory, frame=trim, a=0):
    """Build to the jambs, leaving the glazing and clear openings unobstructed."""
    x, y = center
    k = len(g.v)
    u = -length / 2
    for cx, w, low, top, kind in slots:
        left = cx - w / 2
        right = cx + w / 2
        if left - u > 0.001:
            g.slab(m, u, left, -0.101, 0.101, z, z + h)
        u = right
        if low > 0:
            g.slab(m, left, right, -0.101, 0.101, z, z + low)
        if top < h:
            g.slab(m, left, right, -0.101, 0.101, z + top, z + h)
        if kind == "gap":
            continue
        for xx in (left, right):
            g.box(frame, xx, 0, z + (top + low) / 2, 0.082, 0.255, top - low + 0.039)
        for dz in (low, top):
            g.box(frame, cx, 0, z + dz, w, 0.24, 0.024 if dz == 0 else 0.071)
        if kind == "window":
            # Keepers, centre latch and a return on each jamb.
            for dx in (-1, 1):
                xj = cx + dx * (w * 0.5 - 0.023)
                for dz in (0.26, top - low - 0.26):
                    g.box(chrome, xj, 0.071, z + low + dz, 0.053, 0.025, 0.102)
                g.box(frame, xj, 0.09, z + 0.5 * (top + low), 0.032, 0.029, top - low - 0.053)
            lock = z + low + 0.43 * (top - low)
            g.box(sill, cx, 0.069, lock, 0.065, 0.071, 0.101)
            g.rod(chrome, (cx, 0.094, lock), (cx, 0.143, lock), 0.016, 8)
            g.rod(chrome, (cx - 0.017, 0.143, lock), (cx + 0.094, 0.143, lock), 0.012, 8)
            g.box(frame, cx, -0.022, z + (top + low) / 2, 0.044, 0.121, top - low)
            g.box(frame, cx, -0.032, z + top - 0.417, w, 0.116, 0.041)
            for xx in (cx - w * 0.25, cx + w * 0.25):
                g.box(sill, xx, -0.013, z + low + 0.018, w * 0.47, 0.081, 0.062)
            g.box(shade, cx, -0.027, z + low - 0.055, w + 0.204, 0.43, 0.09)
            g.add(
                window,
                [(xx, 0, z + zz) for xx, zz in ((left, low), (right, low), (right, top), (left, top))],
                [(0, 1, 2, 3)],
            )
        else:
            # Sliding doors are parked in their side pockets. A clear strip of
            # flooring continues through the opening between the recessed tracks.
            g.box(frame, cx, 0, z + top - 0.32, w, 0.198, 0.055)
            g.add(
                clear,
                [(xx, 0, z + zz) for xx, zz in ((left, top - 0.32), (right, top - 0.32), (right, top), (left, top))],
                [(0, 1, 2, 3)],
            )
            for s in (-1, 1):
                xx = cx + s * w * 0.414
                g.box(frame, xx, -0.053, z + top * 0.5 - 0.16, w * 0.18, 0.102, top - 0.32)
                g.box(verdigris, xx, -0.111, z + top * 0.5 - 0.15, w * 0.139, 0.016, top - 0.54)
                g.box(window, xx, -0.124, z + top * 0.59, w * 0.124, 0.014, top * 0.44)
                g.rod(chrome, (xx, -0.204, z + 0.91), (xx, -0.204, z + 1.41), 0.022)
                for zz in (0.93, 1.39):
                    g.rod(chrome, (xx, -0.129, z + zz), (xx, -0.204, z + zz), 0.02)
    if length / 2 - u > 0.001:
        g.slab(m, u, length / 2, -0.101, 0.101, z, z + h)
    g.transform(k, lambda u, v, w: (x + u * cos(a) - v * sin(a), y + u * sin(a) + v * cos(a), w))


def stair(g, x, y, w, start, rise, run, steps):
    dz, dy = rise / steps, run / steps
    for i in range(steps):
        v = y + dy * (i + 0.5)
        h = start + dz * (i + 1)
        g.box(shade, x, v, h - dz * 0.59, w, dy + 0.002, dz * 1.17)
        g.box(verdigris, x, v - dy * 0.5 + 0.008, h - 0.032, w - 0.012, 0.032, 0.04)
        g.box(iron, x, v - dy * 0.5 + 0.055, h + 0.001, w - 0.035, 0.015, 0.004)
        for s in (-1, 1):
            if i % 2 == 0 or i == steps - 1:
                u = x + s * (w * 0.5 - 0.045)
                g.rod(iron, (u, v, h - 0.031), (u, v, h + 0.972), 0.024, 8, flat_caps=True)
                g.turn(chrome, u, v, [(h, 0.052), (h + 0.034, 0.052)], 8, flat_caps=True)
    for s in (-1, 1):
        u = x + s * (w * 0.5 - 0.045)
        for z, m, r in ((0.98, oak, 0.042), (0.58, iron, 0.018), (0.31, iron, 0.017), (-0.17, sill, 0.064)):
            g.rod(m, (u, y, start + z + 0.5 * dz), (u, y + run, start + rise + z + 0.5 * dz), r)


def barrier(g, x1, y1, x2, y2, z):
    n = max(1, round(((x2 - x1) ** 2 + (y2 - y1) ** 2) ** 0.5 / 0.47))
    for i in range(n + 1):
        x = x1 + (x2 - x1) * i / n
        y = y1 + (y2 - y1) * i / n
        g.rod(iron, (x, y, z), (x, y, z + 1.059), 0.024, 8)
    for dz in (0.28, 0.56, 0.84, 1.06):
        g.rod(oak if dz > 1 else iron, (x1, y1, z + dz), (x2, y2, z + dz), 0.038 if dz > 1 else 0.016)


def workbench(g):
    g.rounded(maple, 0, 0, 0.768, 2.27, 1, 0.064, 0.044, 0.006)
    g.rounded(teak, 0, 0, 0.731, 2.19, 0.914, 0.044, 0.042, 0.005)
    # Knock-down frame. Rails meet on the legs and the recessed fasteners
    # remain visible when sitting on either side of the workbench.
    for s in (-1, 1):
        x = s * 0.99
        for t in (-1, 1):
            y = t * 0.386
            for h in (0.245, 0.661):
                g.rod(chrome, (x, y, h), (x + s * 0.043, y, h), 0.011, 8)
                g.rod(iron, (x + s * 0.043, y, h), (x + s * 0.045, y, h), 0.005, 6)
            g.box(ash, x - s * 0.053, y - t * 0.055, 0.68, 0.132, 0.085, 0.113, -0.74 * s * t)
            g.rod(bronze, (x, y - t * 0.058, 0.637), (x, y - t * 0.058, 0.626), 0.009, 7)
        g.box(ash, 0, s * 0.388, 0.692, 2.04, 0.037, 0.116)
        for v in (-0.386, 0.386):
            g.frustum(ash, x, v, 0.012, 0.728, 0.049, 0.049, 0.081, 0.081)
            g.rod(rubber, (x, v, 0), (x, v, 0.018), 0.031, 8)
        g.box(ash, x, 0, 0.238, 0.061, 0.796, 0.069)
        g.box(ash, x, 0, 0.686, 0.068, 0.796, 0.113)


def long_settee(g):
    g.rounded(teak, 0, 0, 0.173, 2.206, 0.91, 0.127, 0.062, 0.017)
    for s in (-1, 1):
        for t in (-1, 1):
            g.turn(teak, s * 0.885, t * 0.352, [(0, 0.044), (0.124, 0.063)], 12)
        g.rounded(velvet, s * 1.003, 0, 0.416, 0.205, 0.902, 0.54, 0.081, 0.062)
        g.rounded(velvet, s * 0.449, -0.083, 0.351, 0.881, 0.75, 0.243, 0.074, 0.057)
        g.rounded(velvet, s * 0.449, 0.338, 0.601, 0.881, 0.24, 0.631, 0.088, 0.064)
        for d in (-0.216, 0, 0.216):
            g.ell(velvet, s * 0.449 + d, 0.218, 0.663, 0.018, 0.009, 0.018, 7)
        g.rounded(canvas, s * 0.792, 0.161, 0.592, 0.226, 0.404, 0.343, 0.081, 0.072)


def canteen(g):
    g.box(iron, 0, 0, 0.023, 3.063, 0.511, 0.046)
    for i in range(5):
        x = (i - 2) * 0.632
        if i in (0, 1):
            g.box(teak, x, 0, 0.378, 0.632, 0.611, 0.717)
            g.box(teak, x, 0.286, 0.811, 0.632, 0.036, 0.159)
        else:
            g.box(teak, x, 0, 0.456, 0.632, 0.611, 0.871)
        g.box(maple, x, -0.318, 0.456, 0.624, 0.034, 0.825)
        g.rod(iron, (x - 0.13, -0.372, 0.759), (x + 0.13, -0.372, 0.759), 0.009)
        for s in (-1, 1):
            g.rod(iron, (x + s * 0.109, -0.323, 0.759), (x + s * 0.109, -0.38, 0.759), 0.012)
    # Real recessed rectangular basin and honed draining ribs. The cabinet
    # below the sink has a void for the bowl, not a solid slab behind it.
    for lo, hi in ((-1.605, -1.001), (-0.421, 1.605)):
        g.box(ivory, (lo + hi) * 0.5, 0, 0.907, hi - lo, 0.724, 0.073)
    for side in (-1, 1):
        g.box(ivory, -0.711, 0.277 * side, 0.907, 0.58, 0.17, 0.073)
        g.box(chrome, -0.711, 0.199 * side, 0.948, 0.633, 0.035, 0.014)
        g.box(chrome, -0.711 + 0.299 * side, 0, 0.948, 0.035, 0.388, 0.014)
        g.box(sill, -0.711, 0.185 * side, 0.859, 0.583, 0.014, 0.187)
        g.box(sill, -0.711 + 0.286 * side, 0, 0.859, 0.014, 0.366, 0.187)
    g.box(chrome, -0.711, 0, 0.769, 0.577, 0.375, 0.02)
    g.turn(iron, -0.711, 0.072, [(0.778, 0.032), (0.782, 0.032)], 18)
    for i in range(6):
        a = i * tau / 6
        g.turn(chrome, -0.711 + 0.019 * cos(a), 0.072 + 0.019 * sin(a), [(0.781, 0.004), (0.784, 0.004)], 8)
    for i in range(7):
        g.rod(sill, (-1.081, (i - 3) * 0.052, 0.944), (-1.483, (i - 3) * 0.052, 0.944), 0.004, 6)
    for j in (-1, 1):
        x = -0.711 + j * 0.119
        g.turn(chrome, x, 0.275, [(0.942, 0.028), (0.954, 0.027), (1.012, 0.018)], 10)
        g.box(chrome, x + j * 0.024, 0.275, 1.012, 0.09, 0.026, 0.017)
        g.box(rose if j < 0 else blue, x + j * 0.048, 0.275, 1.022, 0.016, 0.016, 0.004)
    g.pipe(
        chrome,
        [
            (-0.711, 0.271, 0.93),
            (-0.711, 0.271, 1.205),
            (-0.711, 0.238, 1.27),
            (-0.711, 0.068, 1.27),
            (-0.711, 0.006, 1.233),
            (-0.711, 0.006, 1.178),
        ],
        0.018,
    )
    g.rounded(iron, 0.975, 0.079, 1.187, 0.49, 0.457, 0.492, 0.037, 0.014)
    g.rounded(chrome, 0.975, 0.079, 1.195, 0.526, 0.472, 0.311, 0.038, 0.012)
    g.box(ebony, 0.975, -0.165, 1.209, 0.411, 0.031, 0.243)
    for i in range(4):
        g.ell((rose, trim, trim, moss)[i], 0.853 + 0.079 * i, -0.186, 1.264, 0.011, 0.006, 0.011, 7)
    # A double group head over the slotted drip tray. The drain slots are
    # inset dark strips, keeping the tray and cabinet in the same mesh.
    g.rounded(iron, 0.975, -0.22, 1.001, 0.469, 0.25, 0.046, 0.032, 0.008, 3)
    g.rounded(chrome, 0.975, -0.25, 1.024, 0.426, 0.146, 0.004, 0.018, 0.001, 2)
    for j in range(9):
        g.rounded(ebony, 0.975 + (j - 4) * 0.044, -0.252, 1.026, 0.012, 0.109, 0.001, 0.005, 0, 2)
    for x in (0.879, 1.071):
        g.turn(chrome, x, -0.212, [(1.181, 0.041), (1.19, 0.055), (1.214, 0.055)], 14, flat_caps=True)
        g.turn(ebony, x, -0.212, [(1.16, 0.013), (1.18, 0.018), (1.183, 0.036)], 12, flat_caps=True)
        g.rod(chrome, (x, -0.251, 1.199), (x, -0.293, 1.205), 0.009)
        g.rod(iron, (x, -0.282, 1.203), (x, -0.345, 1.211), 0.013, 10, 0.017, flat_caps=True)
    # Keep the cups clear of the machine and its drip tray.
    for i in range(6):
        x = -0.225 + (i % 3) * 0.268
        y = -0.139 + (i // 3) * 0.247
        g.turn(
            trim,
            x,
            y,
            [
                (0.9435, 0.044), (0.949, 0.044), (0.958, 0.051), (1.052, 0.064),
                (1.055, 0.062), (1.053, 0.059), (0.973, 0.048), (0.964, 0.039),
            ],
            16,
            flat_caps=True,
        )
        # Both roots enter the glaze without protruding into the cup.
        g.pipe(
            trim,
            [(x + u, y, z) for u, z in (
                (0.060, 1.033), (0.079, 1.035), (0.091, 1.026), (0.093, 1.011),
                (0.084, 0.994), (0.067, 0.981), (0.053, 0.978),
            )],
            0.005, 8,
        )


def team_lockers(g):
    g.rounded(satin, 0, 0, 1.024, 2.16, 0.545, 2.048, 0.023, 0.006)
    for i in range(6):
        x = (i - 2.5) * 0.354
        g.rounded(verdigris, x, -0.29, 1.055, 0.344, 0.039, 1.918, 0.017, 0.004)
        g.box(iron, x, -0.312, 1.754, 0.186, 0.015, 0.102)
        g.box(trim, x, -0.321, 1.754, 0.163, 0.004, 0.086)
        reading_room._type(g, navy, f"{i + 1:02}", (x, -0.324, 1.754), 0.053)
        g.rounded(navy, x - 0.116, -0.313, 1.153, 0.057, 0.028, 0.214, 0.01, 0.004)
        g.rod(chrome, (x - 0.116, -0.347, 1.085), (x - 0.116, -0.347, 1.218), 0.01)
        for z in (1.085, 1.218):
            g.rod(chrome, (x - 0.116, -0.322, z), (x - 0.116, -0.351, z), 0.01)
        g.rod(chrome, (x - 0.116, -0.32, 1.287), (x - 0.116, -0.337, 1.287), 0.023, 12)
        g.box(iron, x - 0.116, -0.338, 1.287, 0.008, 0.006, 0.026)
        for z in (0.253, 1.86):
            for j in range(3):
                louver(g, sill, iron, x, -0.3095, z + j * 0.041, 0.206)


def slat_bench(g, extension=0):
    for i in range(4):
        g.rounded(maple, 0, (i - 1.5) * 0.11, 0.451, 2.08, 0.105, 0.052, 0.021, 0.009, 2)
    for s in (-1, 1):
        for y in (-0.179, 0.179):
            g.turn(rubber, s * 0.826, y, [(-extension, 0.035), (0.023, 0.034)], 6, flat_caps=True)
            g.turn(chrome, s * 0.826, y, [(0.023, 0.034), (0.041, 0.031)], 8, flat_caps=True, caps=(False, True))
        # Land both slat ends on pressed saddles, with a socket for the
        # longitudinal stretcher. Seat and foot elevations are invariant.
        g.box(iron, s * 0.826, 0, 0.4175, 0.084, 0.404, 0.015)
        g.rod(chrome, (s * 0.759, 0, 0.375), (s * 0.826, 0, 0.375), 0.034, 9, flat_caps=True)
        g.pipe(
            iron,
            [
                (s * 0.826, -0.179, 0.014),
                (s * 0.826, -0.179, 0.335),
                (s * 0.826, -0.132, 0.382),
                (s * 0.826, 0.127, 0.382),
                (s * 0.826, 0.179, 0.343),
                (s * 0.826, 0.179, 0.014),
            ],
            0.029,
            9,
        )
    g.rod(iron, (-0.774, 0, 0.375), (0.774, 0, 0.375), 0.029, 9)


def drinks(g):
    for i, m in enumerate([navy, blue, sun, orange, moss]):
        x = (i - 2) * 0.105
        g.turn(
            m,
            x,
            0,
            [
                (0, 0.036),
                (0.012, 0.041),
                (0.167, 0.041),
                (0.186, 0.036),
                (0.207, 0.04),
                (0.216, 0.026),
                (0.233, 0.026),
            ],
            14,
            flat_caps=True,
        )
        g.turn(trim, x, 0, [(0.074, 0.0413), (0.126, 0.0413)], 14, flat_caps=True)
        g.turn(
            iron, x, 0,
            [(0.222, 0.031), (0.249, 0.031), (0.253, 0.027), (0.255, 0.013), (0.273, 0.013)],
            14, flat_caps=True,
        )
        g.turn(m, x, 0, [(0.267, 0.016), (0.271, 0.017), (0.275, 0.015)], 12, flat_caps=True)
        reading_room._type(g, navy, str(i + 1), (x, -0.0417, 0.101), 0.031)


def soccer_ball(g):
    """Padded panels generated around the edges of a truncated icosahedron."""
    phi = (1 + 5**0.5) / 2
    verts = []
    for i in (-1, 1):
        for j in (-phi, phi):
            verts.extend(map(Vector, ((0, i, j), (i, j, 0), (j, 0, i))))

    def edge(i, j):
        return (verts[i] * 2 + verts[j]).normalized()

    def neighbor(i, j):
        return (verts[i] - verts[j]).length < 2.01

    def patch(pts, m):
        ctr = sum(pts, Vector()).normalized()
        u = ctr.orthogonal().normalized()
        pts.sort(key=lambda p: atan2(p.dot(ctr.cross(u)), p.dot(u)))
        ring = []
        for k in range(len(pts)):
            a = pts[k]
            b = pts[(k + 1) % len(pts)]
            ring.extend([a, (a + b).normalized()])
        g.skin(
            m,
            [
                [p.lerp(ctr, bend).normalized() * r for p in ring]
                for bend, r in (
                    (0.009, 0.108),
                    (0.026, 0.1093),
                    (0.068, 0.1102),
                    (0.55, 0.1115),
                    (0.87, 0.1119),
                )
            ],
        )

    for i in range(12):
        patch([edge(i, j) for j in range(12) if j != i and neighbor(i, j)], rubber)
    for i, j, k in combinations(range(12), 3):
        if neighbor(i, j) and neighbor(i, k) and neighbor(j, k):
            patch([edge(a, b) for a, b in ((i, j), (j, i), (j, k), (k, j), (k, i), (i, k))], trim)
    g.ell(rubber, 0, 0, 0, 0.1079, 0.1079, 0.1079, 20)


def marker_cone(g):
    g.rounded(orange, 0, 0, 0.014, 0.26, 0.26, 0.028, 0.023, 0.005, 2)
    g.turn(
        orange,
        0,
        0,
        [(0.026, 0.107), (0.035, 0.107), (0.038, 0.101), (0.342, 0.021), (0.344, 0.016), (0.29, 0.027)],
        20,
    )
    for z in (0.106, 0.213):
        r = 0.102 - (z - 0.038) * 0.263
        g.turn(trim, 0, 0, [(z, r), (z + 0.043, r - 0.0113)], 20)


def kit_cage(g):
    for s in (-1, 1):
        for t in (-1, 1):
            x, y = 0.526 * s, 0.298 * t
            g.rod(iron, (x - 0.032, y, 0.078), (x + 0.032, y, 0.078), 0.077, 12)
            g.rod(chrome, (x, y, 0.079), (x, y, 0.206), 0.022)
            g.rod(rose, (x, y, 0.155), (x, y, 0.912), 0.022)
        g.rod(rose, (s * 0.526, -0.302, 0.904), (s * 0.526, 0.302, 0.904), 0.024)
        g.rod(rose, (-0.526, s * 0.299, 0.904), (0.526, s * 0.299, 0.904), 0.024)
        for i in range(10):
            g.rod(bronze, ((i - 4.5) * 0.104, s * 0.299, 0.168), ((i - 4.5) * 0.104, s * 0.299, 0.91), 0.006, 5)
        for i in range(5):
            g.rod(bronze, (s * 0.526, (i - 2) * 0.122, 0.168), (s * 0.526, (i - 2) * 0.122, 0.91), 0.006, 5)
        for j in range(6):
            z = 0.221 + j * 0.123
            g.rod(bronze, (s * 0.526, -0.302, z), (s * 0.526, 0.302, z), 0.006, 5)
            g.rod(bronze, (-0.526, s * 0.299, z), (0.526, s * 0.299, z), 0.006, 5)
    g.rounded(rose, 0, 0, 0.179, 1.089, 0.625, 0.037, 0.039, 0.008)


def ball_cart(site, x, y, z):
    site.part(kit_cage, x, y, z)
    for i in range(4):
        for j in range(2):
            for k in range(3 - (i + j) % 2):
                site.part(
                    soccer_ball,
                    x + (i - 1.5) * 0.225 + 0.066 * (k % 2),
                    y + (j - 0.5) * 0.228,
                    z + 0.31 + k * 0.214,
                    i + j * 0.437 - k * 0.845,
                )


def tactics(g):
    g.box(satin, 0, 0, 1.45, 2.41, 0.072, 1.51)
    g.box(trim, 0, -0.045, 1.45, 2.33, 0.022, 1.43)
    g.box(moss, 0, -0.06, 1.45, 2.22, 0.011, 1.32)

    def draw(x1, z1, x2, z2):
        g.box(
            trim,
            (x1 + x2) / 2,
            -0.067,
            1.45 + (z1 + z2) / 2,
            abs(x2 - x1) + 0.013,
            0.003,
            abs(z2 - z1) + 0.013,
        )

    draw(0, -0.59, 0, 0.59)
    g.arch(trim, 0, -0.067, 1.45, 0.18, 0.18, 0.013, 0.004, 36, 0, tau)
    for s in (-1, 1):
        draw(-1, s * 0.59, 1, s * 0.59)
        draw(s, -0.59, s, 0.59)
        draw(0.69 * s, -0.331, 0.69 * s, 0.331)
        for v in (-1, 1):
            draw(0.69 * s, 0.331 * v, s, 0.331 * v)
        for i, (x, h) in enumerate(
            [
                (0.91, 0),
                (0.644, 0.368),
                (0.592, 0.125),
                (0.608, -0.122),
                (0.688, -0.389),
                (0.339, 0.243),
                (0.362, -0.055),
                (0.421, -0.294),
                (0.125, 0.394),
                (0.098, 0.042),
                (0.16, -0.354),
            ]
        ):
            xx = x * s
            z = 1.45 + h * s
            g.rod(blue if s == 1 else rose, (xx, -0.067, z), (xx, -0.093, z), 0.047, 18)
            reading_room._type(g, trim, str(i + 1), (xx, -0.094, z), 0.036)
    g.box(chrome, 0, -0.077, 0.74, 2.326, 0.108, 0.029)
    for j in range(3):
        g.rod((blue, rose, iron)[j], (0.47 + 0.157 * j, -0.083, 0.771), (0.6 + 0.157 * j, -0.083, 0.771), 0.014)
    for s in (-1, 1):
        g.rod(chrome, (s * 0.938, 0, 0.157), (s * 0.938, 0, 0.698), 0.022)
        g.box(iron, s * 0.938, 0, 0.116, 0.072, 0.761, 0.071)
        for t in (-1, 1):
            g.rod(rubber, (s * 0.938 - 0.032, t * 0.321, 0.047), (s * 0.938 + 0.032, t * 0.321, 0.047), 0.047)


def tall_shelves(g, theme):
    """Painted steel shelving with a twin rear brace and folded shelf lips."""
    rng = Random(733 + theme)
    for x in (-0.884, 0.884):
        for y in (-0.266, 0.266):
            g.box(iron, x, y, 1.124, 0.056, 0.046, 2.248)
            for j in range(14):
                g.box(sill, x, y - 0.024, 0.185 + j * 0.151, 0.011, 0.004, 0.021)
        g.rod(sill, (x, 0.267, 0.121), (-x, 0.267, 2.128), 0.015)
    for j in range(5):
        z = 0.123 + j * 0.503
        g.box(verdigris, 0, 0, z - 0.022, 1.776, 0.55, 0.044)
        g.box(satin, 0, -0.273, z - 0.02, 1.786, 0.014, 0.049)
        if theme == 0 and j in (1, 2):
            for i in range(6):
                x = (i - 2.5) * 0.278
                tint = (blue, orange, rose)[(i + j) % 3]
                for k in range(3):
                    zz = z + 0.037 * k
                    g.box(tint, x, 0, zz + 0.01, 0.235, 0.235, 0.019)
                    g.turn(tint, x, 0, [(zz + 0.018, 0.089), (zz + 0.277, 0.018)], 12)
            continue
        if theme == 1 and j in (1, 3):
            for i in range(4):
                x = (i - 1.5) * 0.397
                for k in range(4):
                    lo = z + k * 0.046
                    g.turn(
                        peach,
                        x,
                        0,
                        [
                            (lo, 0.092),
                            (lo + 0.192, 0.128),
                            (lo + 0.195, 0.135),
                            (lo + 0.232, 0.137),
                            (lo + 0.232, 0.117),
                            (lo + 0.195, 0.114),
                            (lo + 0.021, 0.082),
                        ],
                        14,
                    )
            continue
        if j != 4 and (j + theme) % 3 == 1:
            for i in range(17):
                x = (i - 8) * 0.096
                tint = rng.choice([navy, teak, rose, sage, moss, blue])
                h = 0.345 if i % 5 != 1 else 0.325
                g.box(tint, x, 0, z + h / 2, 0.092, 0.32, h)
                g.box(trim, x, -0.164, z + h - 0.122, 0.057, 0.012, 0.17)
                for d in (0.072, 0.09, 0.107):
                    g.box(sill, x, -0.171, z + h - d, 0.049, 0.002, 0.007)
                g.rod(iron, (x, -0.158, z + 0.057), (x, -0.171, z + 0.057), 0.019, 8)
            continue
        for i in range(3 if j != 4 else 2):
            x = (i - 1) * 0.552
            c = rng.choice([canvas, peach, blue, sage, shade])
            g.box(c, x, 0, z + 0.157, 0.511, 0.441, 0.311)
            g.box(c, x, 0, z + 0.315, 0.537, 0.458, 0.059)
            g.box(iron, x, -0.221, z + 0.235, 0.122, 0.01, 0.028)
            g.box(trim, x, -0.228, z + 0.134, 0.263, 0.01, 0.095)
            reading_room._type(g, navy, f"{j + 1} - {i + 1}", (x, -0.234, z + 0.134), 0.034)


def bench_shelter(g):
    """Canted canopy over seven folded polymer seats."""
    g.box(sill, 0, 0, 0.031, 4.556, 1.446, 0.062)
    for i in range(8):
        x = (i - 3.5) * 0.618
        # Clamp the rear mullions to the plinth, with a shoe returning
        # around its front edge where the end uprights overhang by 18 mm.
        g.box(satin, x, 0.546, 0.076, 0.175, 0.123, 0.028)
        for dx in (-0.059, 0.059):
            g.turn(iron, x + dx, 0.546, [(0.09, 0.014), (0.101, 0.014)], 6, smooth=False)
        points = [(x, 0.546, 0.08), (x, 0.546, 1.612)]
        points.extend((x, 0.012 + 0.534 * cos(j * pi / 18), 1.612 + 0.534 * sin(j * pi / 18)) for j in range(1, 10))
        points.append((x, -0.741, 2.146))
        g.pipe(iron, points, 0.026)
        if i:
            corners = [(xx, y, z) for _, y, z in points for xx in (x - 0.618, x)]
            g.add(window, corners, [(q, q + 1, q + 3, q + 2) for q in range(0, len(corners) - 2, 2)], True)
        if i in (0, 7):
            g.add(clear, points + [(x, -0.741, 0.066)], [tuple(range(len(points) + 1))])
            g.box(satin, x, -0.697, 0.079, 0.148, 0.179, 0.034)
            g.box(iron, x, -0.755, 0.047, 0.141, 0.064, 0.03)
            g.turn(iron, x, -0.655, [(0.096, 0.018), (0.108, 0.018)], 6, smooth=False)
            g.rod(satin, (x, -0.741, 0.091), (x, -0.741, 2.145), 0.031)
        if i % 2 == 1:
            g.pipe(
                iron,
                [
                    (x - 0.312, -0.28, 0.06),
                    (x - 0.312, -0.28, 0.372),
                    (x - 0.312, 0.283, 0.372),
                    (x - 0.312, 0.283, 0.06),
                ],
                0.027,
            )
    g.box(navy, 0, -0.741, 2.129, 4.457, 0.084, 0.239)
    g.box(sun, 0, -0.788, 2.033, 4.452, 0.018, 0.022)
    label(g, trim, "TRACEN   /   FOOTBALL   CLUB", 0, -0.788, 2.144, 0.112, 2.29)
    for d in (-0.181, 0.19):
        g.box(sill, 0, d, 0.402, 4.165, 0.056, 0.052)
    for j in range(7):
        x = (j - 3) * 0.618
        # Contoured seat with a lumbar return and crest rolled around the back.
        path = [
            (-0.319, 0.417),
            (-0.33, 0.449),
            (-0.298, 0.481),
            (-0.19, 0.493),
            (0.089, 0.457),
            (0.175, 0.471),
            (0.213, 0.551),
            (0.231, 0.711),
            (0.258, 0.889),
            (0.302, 0.956),
            (0.327, 0.961),
            (0.347, 0.934),
            (0.311, 0.803),
            (0.278, 0.552),
            (0.237, 0.432),
            (0.192, 0.411),
        ]
        loops = []
        for d, z in path:
            # Fade out the raised pan edges into the rolled shoulder.
            t = min(1, max(0, (z - 0.5) / 0.45))
            blend = t * t * (3 - 2 * t)
            edge = 0.012 + 0.04 * blend
            rise = 0.039 - 0.075 * blend
            loops.append(
                [
                    (x + t * 0.256, d - edge * t * t, z + rise * t * t)
                    for t in (-1, -0.88, -0.48, 0, 0.48, 0.88, 1)
                ]
            )
        m = blue if j % 2 == 0 else satin
        g.add(
            m,
            [p for row in loops for p in row],
            [
                (k + i, k + i + 1, k2 + i + 1, k2 + i)
                for k in range(0, len(path) * 7, 7)
                for k2 in [(k + 7) % (len(path) * 7)]
                for i in range(6)
            ],
            True,
        )
        for s in (0, 6):
            g.add(m, [row[s] for row in loops], [tuple(range(len(path)))[:: 1 if s == 0 else -1]])


def pennant(g):
    g.turn(rubber, 0, 0, [(0.033, 0.086), (0.12, 0.046), (0.175, 0.029)], 12)
    g.rod(trim, (0, 0, 0.175), (0, 0, 1.667), 0.018, 12, 0.014)
    g.ell(sun, 0, 0, 1.67, 0.026, 0.026, 0.029, 9)
    for k in range(2):
        pts = [
            (
                0.438 * u / 12,
                0.059 * sin(u * 0.641) * u / 12,
                1.241 + 0.188 * k + 0.188 * v + 0.029 * sin(u * 0.561) * u / 12,
            )
            for u in range(13)
            for v in (0, 1)
        ]
        g.add(orange if k else sun, pts, [(i, i + 2, i + 3, i + 1) for i in range(0, 24, 2)], True)


def sideline_tufts(g):
    rng = Random(193)
    u = rng.uniform
    for _ in range(4750):
        x = u(-3.2, 3.2)
        y = u(-0.64, 0.64)
        h = u(0.012, 0.046)
        m = rng.choice([moss, leaf, sage, straw, moss])
        g.add(
            m,
            [
                (x - 0.0021, y, 0.03),
                (x + 0.0021, y + 0.002, 0.03),
                (x + u(-0.021, 0.021), y + u(-0.019, 0.019), 0.031 + h),
            ],
            [(0, 1, 2)],
        )


def open_training(site):
    """Keep the middle clear and set the changeover station by the north gate."""
    site.part(change_board, -97.995, 63.8, 2.618)
    for x in (-137, -119):
        site.part(striped_towel, x + 1.238, 62.35)

        site.part(bench_shelter, x, 62.35, 0, rounding=0.003)
        site.part(drinks, x - 1.538, 61.34, 0.031)
        site.part(soccer_ball, x + 0.661, 61.36, 0.143, 0.92)
        site.part(soccer_ball, x + 0.41, 61.51, 0.143, 0.78)
    for x in (-165.5, -89.5):
        for y in (12, 60):
            site.part(pennant, x, y, 0, 0.783)
    ball_cart(site, -124.12, 62.504, 0.03)
    for k in range(6):
        site.part(marker_cone, -148.53 + k * 1.616, 57.18 + 0.453 * (k % 2), 0.031, 0.08 * k)
    site.part(soccer_ball, -148.42, 56.587, 0.143)
    for x in (-141.3, -141.586, -141.846):
        site.part(soccer_ball, x, 56.96, 0.143, x)
    for i in range(12):
        for side in (-1, 1):
            site.part(sideline_tufts, -163 + i * 6.43, 36 + side * 24.74, 0, pi * (i % 2))


def scoreboard(g):
    """Mechanical flip cards suspended from wire loops on a wheeled scoreboard."""
    for s in (-1, 1):
        x = s * 1.493
        g.box(iron, x, 0, 1.201, 0.094, 0.103, 2.133)
        g.box(sill, x, 0, 0.154, 0.13, 1.032, 0.106)
        for t in (-1, 1):
            y = t * 0.399
            g.rod(iron, (x - 0.041, y, 0.08), (x + 0.041, y, 0.08), 0.08, 16, flat_caps=True)
            for side in (-1, 1):
                g.rod(
                    sill, (x + 0.041 * side, y, 0.08), (x + 0.049 * side, y, 0.08), 0.048, 12, 0.039, flat_caps=True
                )
            g.rod(chrome, (x - 0.056, y, 0.08), (x + 0.056, y, 0.08), 0.018, 8, flat_caps=True)
    g.box(navy, 0, 0, 1.509, 3.054, 0.126, 1.508)
    g.box(iron, 0, -0.062, 1.463, 2.918, 0.069, 1.26)
    g.box(iron, 0, 0, 2.269, 3.097, 0.173, 0.066)
    label(g, trim, "TRACEN   /   TRAINING    MATCH", 0, -0.1, 2.141, 0.102, 2.162)
    for s in (-1, 1):
        x = 0.708 * s
        g.box(satin if s < 0 else rose, x, -0.1, 1.906, 1.319, 0.028, 0.219)
        label(g, trim, "HOME" if s < 0 else "AWAY", x, -0.116, 1.908, 0.126)
        for j in range(2):
            u = x + (j - 0.5) * 0.486
            g.box(trim, u, -0.097, 1.303, 0.468, 0.038, 0.731)
            g.box(iron, u, -0.119, 1.306, 0.454, 0.022, 0.71)
            # One outline per digit. Stacked line segments flicker at the corners.
            digit = "0" if j == 0 else ("2" if s < 0 else "1")
            label(g, trim, digit, u, -0.132, 1.289, 0.495, 0.201 if digit == "1" else 0.307)
            for dx in (-0.142, 0.142):
                xx = u + dx
                g.rod(sill, (xx, -0.129, 1.618), (xx, -0.14, 1.618), 0.026, 12, flat_caps=True)
                loop = [(xx, -0.132, 1.618), (xx, -0.157, 1.625)]
                loop.extend(
                    (xx, -0.126 - 0.038 * cos(i * pi / 8), 1.674 + 0.038 * sin(i * pi / 8)) for i in range(9)
                )
                g.pipe(chrome, loop, 0.0075, 6)
    for h in (1.184, 1.42):
        g.rod(trim, (0, -0.102, h), (0, -0.116, h), 0.042, 12)


def striped_towel(g):
    """A towel draped over one of the dugout seats, with stripe and fringe geometry."""
    path = [
        (0.121, 0.584),
        (0.145, 0.771),
        (0.217, 0.921),
        (0.265, 0.973),
        (0.298, 0.979),
        (0.335, 0.958),
        (0.396, 0.739),
        (0.431, 0.619),
    ]
    vs = []
    for j, (d, z) in enumerate(path):
        for i in range(21):
            u = i / 20
            vs.append(((u - 0.5) * 0.313, d + 0.011 * cos(19 * u + j * 0.08), z + 0.011 * sin(24 * u + j * 0.15)))
    for i in range(20):
        tint = blue if i in (1, 3, 16, 18) else canvas
        strip = [p for j in range(0, 168, 21) for p in (vs[j + i], vs[j + i + 1])]
        g.add(tint, strip, [(j, j + 1, j + 3, j + 2) for j in range(0, 14, 2)], True)
    for i in range(21):
        x, y, z = vs[i]
        g.rod(canvas, (x, y, z), (x - 0.007, y - 0.003, z - 0.022), 0.002, 4)


def change_board(g):
    """Double-sided pitch entrance tablet, bolted to the goal-side stanchions."""
    for side in (-1, 1):
        g.box(iron, side * 1.908, 0, 0.032, 0.077, 0.216, 0.243)
    g.box(navy, 0, 0, 0, 4.216, 0.089, 0.41)
    g.box(sun, 0, -0.052, -0.172, 4.192, 0.027, 0.018)
    label(g, trim, "サッカー場   /   FOOTBALL", 0, -0.047, 0.029, 0.194, 3.191)
    start = len(g.v)
    label(g, trim, "WEST CAMPUS   /   西地区", 0, -0.047, 0.029, 0.194, 3.191)
    g.transform(start, lambda x, y, z: (-x, -y, z))


def cottage_border(g):
    """Meadow strips include white daisies bending above the shorter blades."""
    rng = Random(391)
    for _ in range(197):
        x, y = rng.uniform(-1, 1), rng.uniform(-0.426, 0.426)
        h = rng.uniform(0.044, 0.171)
        for a in (0, 2.44, 4.88):
            g.add(
                leaf if h > 0.081 else moss,
                [
                    (x - 0.008, y, 0.006),
                    (x + 0.008, y + 0.007, 0.006),
                    (x + 0.051 * cos(a), y + 0.051 * sin(a), h * 0.793),
                ],
                [(0, 1, 2)],
            )
        if rng.random() < 0.198:
            v = Vector((x + 0.023, y - 0.027, h))
            g.rod(moss, (x, y, 0), v, 0.0021, 4)
            for j in range(7):
                a = j * tau / 7
                n = Vector((0.017 * cos(a), 0.017 * sin(a), 0.008))
                p = Vector((-0.007 * sin(a), 0.007 * cos(a), 0))
                g.add(trim, [v, v + n * 0.54 - p, v + n, v + n * 0.54 + p], [(0, 1, 2, 3)])
            g.ell(sun, *v, 0.0064, 0.0064, 0.0054, 4)
