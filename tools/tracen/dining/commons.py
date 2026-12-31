"""East dining commons. In local coordinates +Y faces the serving windows.

Tables, chairs and planters instance shared models. The raised gallery stops
short of the northern entrance and the serving hatch has a staffed side aisle.
"""

from math import cos, pi, sin, tau
from random import Random

from craft import (
    Mesh,
    clear,
    collection,
    gold,
    instance,
    iron,
    lamp,
    lime,
    mat,
    oak,
    teak,
    trim,
)
from joinery import Form, arc_rect
from teaching.rooms import blackboard, blonde, lit, paper, steel, text

hall = collection("Dining commons   /   East lodge")
joinery = collection("Dais, brick drum and carved posts", hall)
kitchen = collection("Hot counter, collection and tray return", hall)
seating = collection("Tables, stools and chairs", hall)
accents = collection("Menu cards and table service", hall)
lights = collection("Pendants, opal wall lights and downlights", hall)

rng = Random(5421)
H = 0.273
X, Y = -0.623, 1.297
carbon = mat("Café • stove enamel", "493c39", 0.35, 0.16)
bronze = mat("Café • aged brass", "91592f", 0.35, 0.52)
brick = mat(
    "Café • firebrick",
    "8f4335",
    grain=7,
    other="be7557",
    bump=0.007,
    coursing=(0.224, 0.094, "d5b8a0", 0.0036, 0.5),
)
panelling = mat("Café • dark oak", "512d27", 0.4, grain=8, other="865337", bump=0.001)
natural = mat("Café • ash", "b5784c", 0.39, grain=3, other="ddaa71", bump=0.001)
seat = mat("Café • rose upholstery", "d5797a", 0.72, grain=63, other="e5a093", bump=0.00055)
porcelain = mat("Café • porcelain", "fffcf2", 0.22)
cherry = mat("Café • tomato", "bd4937", 0.57)
carrot = mat("Café • squash", "e69d31", 0.48)
leaf = mat("Café • spring greens", "5d983e", 0.64)
darkleaf = mat("Café • fresh herbs", "367447", 0.62)
cream = mat("Café • custard", "f9dda0", 0.46)
opal = mat("Café • warm opal", "ffe1a0", 0.31, glow=3.25, night=7.4)
sterile = mat("Café • kitchen white", "e0eaf2", 0.52, glow=0.73, night=0.53)
lever = mat("Café • polished nickel", "7b7f84", 0.24, 0.355)
board = mat("Café • notice board", "80624a", 0.77)

STUDIES = [("cafeteria", "30   /   Dining commons", (45.71, 65.911, 1.666), (53.74, 65.737, 1.377), 15.45)]


def site(x, y, z):
    return (51 + y, 66 - x, 0.12 + z)


def install(g, name, group, x=0, y=0, z=0, angle=0, bev=0):
    return g.finish(name, group, site(x, y, z), angle - pi / 2, bev)


def place(o, name, x, y, z=0, angle=0):
    return instance(o, name, site(x, y, z), angle - pi / 2)


def label(s, x, y, z, size, m=carbon):
    return text(accents, s, site(x, y, z), -pi / 2, size, m, 0.0007)


def box_ring(g, m, x, y, z, r, thickness, width, h, n=72):
    for i in range(n):
        a = i * tau / n
        g.box(m, x + r * cos(a), y + r * sin(a), z, thickness, width, h, a)


def torus(g, m, x, y, r0, r1, z0, z1, n=96):
    v = []
    f = []
    for i in range(n):
        a = tau * i / n
        for r, z in [(r0, z0), (r1, z0), (r1, z1), (r0, z1)]:
            v.append((x + r * cos(a), y + r * sin(a), z))
        for j in range(4):
            b = 4 * i
            f.append((b + j, b + (j + 1) % 4, (b + (j + 1) % 4 + 4) % (4 * n), (b + j + 4) % (4 * n)))
    g.add(m, v, f)


def platform():
    # Walnut nosings follow the circular counter but straighten at the galleries.
    g = Mesh()
    for i in range(2):
        z = (i + 1) * H / 2
        ext = (1 - i) * 0.327
        g.box(panelling, 1.61, (5.494 - ext) * 0.5, (z - 0.036) * 0.5, 31.55, 5.488 + ext, z - 0.036)
        g.box(natural, 1.61, (5.494 - ext) * 0.5, z - 0.021, 31.557, 5.494 + ext, 0.042)
        g.box(teak, 1.61, -ext - 0.006, z - 0.043, 31.563, 0.047, 0.078)
        g.box(bronze, 1.61, -ext - 0.029, z - 0.036, 31.56, 0.014, 0.012)
        radius = 2.512 + ext
        g.turn(
            panelling,
            X,
            Y,
            [(0.003, radius - 0.03), (z - 0.055, radius - 0.03), (z - 0.047, radius), (z - 0.003, radius)],
            96,
            smooth=False,
        )
        g.turn(natural, X, Y, [(z - 0.004, radius), (z + 0.002, radius)], 96, smooth=False)
    # Fluted side trim, left landing and a low threshold to the entrance.
    g.box(teak, -14.155, 2.721, H * 0.5 - 0.002, 0.086, 5.56, H + 0.006)
    for i in range(2):
        g.box(natural, -14.317 - 0.317 * i, 2.759, 0.0457 * (2 - i), 0.318, 5.498, 0.0914 * (2 - i))
    install(g, "Dining hall   /   curved stair and landing", joinery)
    g = Mesh()
    for x in (-1.081, 1.081):
        g.box(panelling, x, 0, H + 0.385, 0.166, 0.178, 0.769)
        g.box(teak, x, 0, H + 0.076, 0.221, 0.222, 0.152)
        g.box(natural, x, 0, H + 0.731, 0.207, 0.209, 0.112)
        g.frustum(oak, x, 0, H + 0.784, H + 0.861, 0.246, 0.244, 0.107, 0.106)
        for s in (-1, 1):
            g.box(oak, x, 0.088 * s, H + 0.423, 0.113, 0.026, 0.49)
            g.box(panelling, x, 0.101 * s, H + 0.423, 0.078, 0.013, 0.422)
    for z in (0.137, 0.608):
        g.box(teak, 0, 0, H + z, 2.113, 0.101, 0.067)
    g.box(natural, 0, 0, H + 0.65, 2.141, 0.152, 0.04)
    for i in range(13):
        x = (i - 6) * 0.155
        g.turn(
            oak,
            x,
            0,
            [
                (H + z, r)
                for z, r in (
                    (0.15, 0.027),
                    (0.186, 0.027),
                    (0.195, 0.02),
                    (0.23, 0.026),
                    (0.261, 0.016),
                    (0.483, 0.017),
                    (0.5, 0.024),
                    (0.515, 0.018),
                    (0.559, 0.026),
                    (0.59, 0.027),
                )
            ],
            10,
        )
    rail = None
    for x in (-11.313, -7.15, -3.933, 3.168, 7.72, 12.155, 16.016):
        if rail:
            place(rail, "Gallery   /   turned spindles", x, 0.14)
        else:
            rail = install(g, "Gallery   /   turned spindles", joinery, x, 0.14, bev=0.003)


def walls():
    g = Mesh()
    for s in (-1, 1):
        for z, w, d in ((0.135, 0.11, 0.254), (0.292, 0.118, 0.041), (3.848, 0.158, 0.224), (4.047, 0.269, 0.104)):
            if s < 0 and z < 1:
                # Break the skirting across the vestibule and the new oriel.
                for lo, hi in ((-17.51, -11.29), (-6.71, 1.8), (4.2, 17.51)):
                    g.box(panelling, (lo + hi) / 2, s * 5.497, z, hi - lo, w, d)
            else:
                g.box(panelling, 0, s * 5.497, z, 35.02, w, d)
            if s > 0:
                g.box(panelling, 17.47 * s, 0, z, w, 11.031, d)
        for i in range(5):
            x = -12 + 6 * i
            g.box(oak, x, s * 5.475, 2.07, 0.184, 0.135, 4.02)
    # The two white service openings sit in front of the kitchen passage.
    g.box(lime, 0.33, 4.636, 3.225, 20.54, 0.16, 1.756)
    g.box(teak, 0.33, 4.533, 3.435, 20.58, 0.106, 0.081)
    g.box(panelling, 0.33, 4.672, 3.997, 20.58, 0.379, 0.218)
    spans = [(-9.94, -7.6), (-5.55, -4.95), (-3.24, -2.79), (1.504, 2.421), (5.776, 10.60)]
    for a, b in spans:
        g.box(lime, (a + b) * 0.5, 4.636, 1.325, b - a, 0.179, 2.109)
        g.box(oak, (a + b) * 0.5, 4.533, H + 0.281, b - a, 0.097, 0.562)
        g.box(teak, (a + b) * 0.5, 4.497, H + 0.56, b - a, 0.104, 0.041)
    for a, b in [(-7.6, -5.55), (-4.95, -3.24), (2.421, 5.776)]:
        x = (a + b) / 2
        w = b - a
        for end in (a, b):
            g.box(oak, end, 4.541, 1.786, 0.081, 0.19, 1.206)
        g.box(cream, x, 4.511, 2.375, w + 0.16, 0.318, 0.096)
        g.box(opal, x, 4.582, 2.304, w - 0.086, 0.17, 0.038)
        g.box(lime, x, 4.621, 0.771, w, 0.19, 1)
        g.box(teak, x, 4.356, 0.783, w, 0.374, 1.017)
        g.box(blonde, x, 4.269, 1.272, w + 0.126, 0.697, 0.068)
        g.box(steel, x, 4.587, 1.816, w, 0.055, 0.044)
        g.box(sterile, x, 5.384, 1.783, w, 0.094, 1.282)
        g.box(steel, x, 4.984, 1.323, w, 0.723, 0.108)
        lamp("Café   /   kitchen glow", lights, site(x, 4.571, 2.194), 20, 15, (0.77, 0.866, 1), 0.895, "AREA")
        for j in range(3):
            xx = x + (j - 1) * w * 0.286
            if a < 0:
                g.box(steel, xx, 4.468, 1.356, 0.394, 0.23, 0.107)
                g.box(steel, xx, 4.565, 1.636, 0.422, 0.371, 0.469)
                g.box(clear, xx, 4.365, 1.614, 0.358, 0.036, 0.29)
            else:
                g.turn(steel, xx, 4.702, [(1.366, 0.149), (1.704, 0.211), (1.759, 0.178), (1.783, 0.075)])
                g.turn(iron, xx, 4.702, [(1.777, 0.046), (1.809, 0.046)])
        for j in range(6):
            g.turn(
                trim,
                b - 0.277,
                4.174,
                [(1.306 + j * 0.022, 0.083), (1.33 + j * 0.022, 0.133), (1.339 + j * 0.022, 0.134)],
            )
    # Clerestory and two inset kitchen doors.
    g.box(panelling, -0.643, 4.336, 3.346, 4.309, 0.898, 1.505)
    for j in range(28):
        g.box(natural, -2.724 + j * 0.154, 3.865, 3.338, 0.144, 0.074, 1.462)
    g.box(gold, -0.641, 3.824, 2.644, 4.363, 0.052, 0.042)
    for side in (-1, 1):
        x = -0.643 + side * 1.59
        g.box(oak, x, 4.56, 1.433, 0.998, 0.233, 2.343)
        g.box(natural, x, 4.426, 1.483, 0.861, 0.081, 2.087)
        g.box(lime, x, 4.352, 1.813, 0.457, 0.067, 0.626)
        g.box(steel, x, 4.304, 1.805, 0.357, 0.042, 0.494)
        g.box(gold, x + 0.305 * side, 4.325, 1.22, 0.04, 0.106, 0.369)
        g.turn(lit, x, 4.085, [(2.581, 0.102), (2.602, 0.131)], 24)
        lamp("Cafeteria   /   menu spot", lights, site(x, 4.085, 2.541), 17, 19, (1, 0.816, 0.543), 0.42, "AREA")
    g.box(steel, -0.641, 4.628, 1.304, 2.282, 0.196, 2.092)
    g.box(lime, -0.641, 4.507, 1.365, 2.144, 0.118, 2.019)
    g.box(oak, -0.641, 4.362, 1.141, 2.221, 0.576, 0.064)
    g.box(steel, -0.641, 4.403, 0.725, 2.17, 0.373, 0.771)
    for j in range(4):
        x = -1.411 + j * 0.508
        g.box(iron, x, 4.241, 1.48, 0.361, 0.263, 0.578)
        g.turn(silver, x, 4.236, [(1.705, 0.163), (1.941, 0.119), (1.986, 0.09)])
        g.box(trim, x, 4.102, 1.589, 0.251, 0.026, 0.093)
    g.box(board, 7.641, 4.52, 1.866, 3.639, 0.104, 1.13)
    for z in (1.307, 2.438):
        g.box(blonde, 7.64, 4.436, z, 3.705, 0.109, 0.065)
    for x in (5.831, 9.45):
        g.box(oak, x, 4.441, 1.86, 0.064, 0.114, 1.189)
    install(g, "Oak servery   /   tray return, kitchen and tea station", kitchen, bev=0.005)
    for x, t in [
        (-6.575, "TRAY  RETURN"),
        (-4.095, "COLLECTION"),
        (-0.643, "TEA   &   COFFEE"),
        (4.105, "D A I L Y     S P E C I A L S"),
    ]:
        y = 4.455 if x != -0.643 else 3.77
        z = 2.622 if x != -0.643 else 3.039
        g = Mesh()
        # Concealed cleats keep the sign face clear of the circular frieze.
        g.box(teak, x, y + 0.069, z, 1.424 if x != 4.105 else 2.373, 0.092, 0.184)
        g.box(oak, x, y, z, 1.52 if x != 4.105 else 2.486, 0.062, 0.256)
        g.box(cream, x, y - 0.036, z, 1.467 if x != 4.105 else 2.424, 0.015, 0.218)
        install(g, "Station   /   timber label", kitchen)
        label(t, x, y - 0.05, z, 0.094)


silver = mat("Café • brushed steel", "b4b7b6", 0.26, 0.72)
platform()
walls()


def ceiling():
    g = Mesh()
    # Deep lateral beams with finer rebates and decorative tail mouldings.
    for j in range(12):
        x = 3.0 * j - 16.5
        # Offset the beams nearest the stove and bakery to clear both collars.
        x += {2: 0.08, 10: -0.08}.get(j, 0)
        for z, w, d in ((4.016, 0.226, 0.179), (3.928, 0.164, 0.043), (3.906, 0.194, 0.034)):
            g.box(panelling, x, 0, z, w, 11.132, d)
    for y in (-4.533, -2.48, 1.61, 4.793):
        for z, d, h in ((4.001, 0.214, 0.22), (3.863, 0.174, 0.067), (3.815, 0.208, 0.034)):
            g.box(panelling, 0, y, z, 35.02, d, h)
    for j in range(23):
        for y in (-4.129, -2.991, -1.34, 1.08, 3.764):
            x = (j - 11) * 1.522
            if (x - X) ** 2 + (y - Y) ** 2 < 5.97 or min(abs(x - u) for u in (-1.5, 1.5)) < 0.175:
                continue
            g.turn(bronze, x, y, [(4.068, 0.088), (4.109, 0.095)], 12)
            g.turn(lit, x, y, [(4.061, 0.066), (4.07, 0.079)], 12)
    install(g, "Refectory   /   coffer beams and spotlights", joinery)
    # One row hangs from a coffer, the other directly from the ceiling.
    for y, top in ((-2.48, 3.798), (2.26, 4.123)):
        first = None
        for x in (-15.6, -12.6, -9.6, -6.6, -3.6, 2.817, 5.817, 8.817, 11.817, 14.817):
            if first:
                place(first, "Pendant   /   brass crown", x, y)
            else:
                first = install(pendant(top), "Pendant   /   brass crown", lights, x, y)
            lamp("Café   /   table glow", lights, site(x, y, 2.985), 24, 44, (1, 0.838, 0.684), 1.28, "AREA")
    for x in (-13, -6, 0, 6, 13):
        lamp("Café   /   reflected fill", lights, site(x, -2.08, 3.551), 72, 13, (0.61, 0.808, 1), 3.8, "AREA")


def pendant(top):
    # Meet at the material changes. Only the diffuser and mounting plate
    # need end discs. The other rings form one continuous outside shell.
    g = Form()
    open_ends = (False, False)
    g.turn(lit, 0, 0, [(3.028, 0.18), (3.032, 0.19)], 20, flat_caps=True, caps=(True, False))
    g.turn(bronze, 0, 0, [(3.032, 0.19), (3.034, 0.197), (3.046, 0.199), (3.057, 0.191)], 20, caps=open_ends)
    g.turn(opal, 0, 0, [(3.057, 0.191), (3.105, 0.168), (3.143, 0.139), (3.177, 0.108), (3.203, 0.078)],
           20, caps=open_ends)
    g.turn(bronze, 0, 0, [(3.203, 0.078), (3.208, 0.084), (3.216, 0.084), (3.241, 0.068),
                          (3.252, 0.042), (3.286, 0.037), (3.297, 0.026)], 20, caps=open_ends)
    g.turn(bronze, 0, 0, [(3.297, 0.026), (3.301, 0.026), (3.307, 0.011), (top - 0.101, 0.011),
                          (top - 0.095, 0.025), (top - 0.084, 0.025), (top - 0.08, 0.048),
                          (top - 0.029, 0.084), (top - 0.022, 0.09), (top, 0.09)],
           20, caps=(False, True), flat_caps=True)
    for a in (0, pi / 2, pi, 3 * pi / 2):
        rib = [(0.081, 3.212), (0.118, 3.189), (0.158, 3.144), (0.186, 3.093), (0.195, 3.046)]
        g.pipe(bronze, [(r * cos(a), r * sin(a), z) for r, z in rib], 0.004, 6)
    return g


def rotunda():
    g = Mesh()
    # A circular American ash frieze with shadow lines between its staves.
    torus(g, natural, 0, 0, 1.647, 2.314, 2.955, 3.087)
    torus(g, bronze, 0, 0, 1.63, 2.347, 3.086, 3.136)
    torus(g, blonde, 0, 0, 1.611, 2.339, 3.136, 3.181)
    torus(g, opal, 0, 0, 2.271, 2.307, 3.178, 3.207)
    torus(g, panelling, 0, 0, 1.612, 2.262, 3.179, 4.074)
    box_ring(g, natural, 0, 0, 3.615, 2.272, 0.046, 0.346, 0.826, 40)
    torus(g, opal, 0, 0, 1.594, 1.641, 3.171, 3.202)
    g.turn(blonde, 0, 0, [(3.48, 1.603), (3.699, 1.605)], 96, smooth=False)
    torus(g, natural, 0, 0, 1.592, 1.616, 3.206, 3.496)
    torus(g, lit, 0, 0, 1.568, 1.594, 3.448, 3.495)
    for i in range(16):
        a = i * tau / 16
        x, y = 1.951 * cos(a), 1.951 * sin(a)
        g.turn(bronze, x, y, [(2.934, 0.079), (2.96, 0.09)], 16)
        g.turn(opal, x, y, [(2.927, 0.049), (2.938, 0.055)], 16)
    install(g, "Serving island   /   illuminated circular cornice", joinery, X, Y)
    for i in range(6):
        a = i * tau / 6
        lamp(
            "Café   /   counter light",
            lights,
            site(X + 1.866 * cos(a), Y + 1.866 * sin(a), 2.898),
            19,
            26,
            (1, 0.838, 0.544),
            0.567,
            "AREA",
        )
    lamp("Café   /   light well", lights, site(X, Y, 3.184), 71, 63, (1, 0.797, 0.557), 1.977, "AREA")
    g = Mesh()
    # Counter, footrest, riser and raised centre tray.
    g.turn(
        panelling,
        0,
        0,
        [
            (H, 1.098),
            (H + 0.069, 1.097),
            (H + 0.177, 1.016),
            (H + 0.811, 1.016),
            (H + 0.921, 1.116),
            (H + 0.948, 1.116),
        ],
        80,
    )
    torus(g, bronze, 0, 0, 1.025, 1.123, H + 0.117, H + 0.147)
    g.turn(oak, 0, 0, [(H + 0.908, 1.087), (H + 0.94, 1.182), (H + 0.981, 1.189)], 80)
    g.turn(blonde, 0, 0, [(H + 0.98, 1.188), (H + 1.009, 1.192), (H + 1.031, 1.178)], 80)
    g.turn(cream, 0, 0, [(H + 1.03, 0.741), (H + 1.117, 0.742), (H + 1.13, 0.753)], 72)
    torus(g, gold, 0, 0, 0.731, 0.751, H + 1.074, H + 1.094)
    torus(g, bronze, 0, 0, 1.171, 1.196, H + 0.226, H + 0.252)
    for j in range(20):
        a = j * tau / 20
        g.rod(
            bronze, (1.01 * cos(a), 1.01 * sin(a), H + 0.238), (1.197 * cos(a), 1.197 * sin(a), H + 0.238), 0.01, 6
        )
        g.box(teak, 1.016 * cos(a), 1.016 * sin(a), H + 0.518, 0.012, 0.021, 0.647, a)
    install(g, "Serving island   /   counter and brass footrest", kitchen, X, Y)
    for i in range(8):
        # Leave two access gaps at each column pair.
        a = (i // 2) * pi / 2 + (-0.245 if i % 2 else 0.245)
        x = X + 1.512 * cos(a)
        y = Y + 1.512 * sin(a)
        g = Mesh()
        g.turn(
            carbon,
            0,
            0,
            [(0, 0.215), (0.017, 0.211), (0.071, 0.073), (0.102, 0.041), (0.656, 0.031), (0.686, 0.094)],
        )
        g.turn(oak, 0, 0, [(0.675, 0.162), (0.716, 0.185), (0.741, 0.182)], 32)
        g.turn(natural, 0, 0, [(0.741, 0.187), (0.761, 0.174)], 32)
        g.box(oak, 0, -0.171, 0.788, 0.343, 0.041, 0.116)
        install(g, "Counter   /   swivel stool", seating, x, y, H + 0.002, a + pi / 2)
    # Full relief on all four sides of the brick piers.
    g = Mesh()
    g.box(brick, 0, 0, 1.936, 0.437, 0.437, 2.057)
    g.box(panelling, 0, 0, 0.614, 0.478, 0.478, 0.684)
    for z, w, h, m in (
        (0.321, 0.576, 0.096, teak),
        (0.386, 0.526, 0.046, bronze),
        (0.911, 0.537, 0.065, oak),
        (0.972, 0.565, 0.073, panelling),
        (1.02, 0.511, 0.037, oak),
    ):
        g.box(m, 0, 0, z, w, w, h)
    for i in range(4):
        a = i * pi / 2
        for r, w, h, m in (
            (0.235, 0.387, 0.384, teak),
            (0.253, 0.35, 0.349, oak),
            (0.269, 0.316, 0.316, panelling),
            (0.28, 0.268, 0.262, teak),
        ):
            g.box(m, r * cos(a), r * sin(a), 0.645, 0.025, w, h, a)
    pier = None
    for sx in (-1, 1):
        for sy in (-1, 1):
            x = X + sx * 1.467
            y = Y + sy * 1.316
            if pier:
                place(pier, "Rotunda   /   raised-panel brick pier", x, y)
            else:
                pier = install(g, "Rotunda   /   raised-panel brick pier", joinery, x, y, bev=0.004)
            for k in range(4):
                if sx == -1 and sy == -1 and k == 0:
                    continue
                angle = k * pi / 2
                place(sconce, "Rotunda   /   brass wall sconce", x, y, 2.37, angle)
            lamp("Sconce   /   soft amber", lights, site(x, y - 0.434, 2.39), 3.7, 11, (1, 0.704, 0.445), 0.135)


def make_sconce():
    g = Mesh()
    g.rod(bronze, (0, -0.21, -0.046), (0, -0.258, -0.046), 0.071, 16)
    g.rod(carbon, (0, -0.246, -0.066), (0, -0.368, -0.115), 0.016, 10)
    g.turn(carbon, 0, -0.366, [(-0.138, 0.022), (-0.081, 0.033), (-0.06, 0.068)], 6)
    g.turn(opal, 0, -0.366, [(-0.062, 0.064), (0.074, 0.097)], 6, smooth=False)
    for i in range(6):
        a = i * tau / 6
        g.rod(
            bronze,
            (0.063 * cos(a), -0.366 + 0.063 * sin(a), -0.062),
            (0.097 * cos(a), -0.366 + 0.097 * sin(a), 0.075),
            0.006,
            6,
        )
    g.turn(bronze, 0, -0.366, [(0.075, 0.114), (0.09, 0.117), (0.13, 0.028), (0.151, 0.013)], 6, smooth=False)
    return install(g, "Rotunda   /   original light", lights, X - 1.467, Y - 1.316, 2.37)


sconce = make_sconce()
ceiling()
rotunda()


round_tables = []
banquets = (-12.234, -8.925, -5.585, 4.369, 7.62, 10.88, 14.622)


def curved_back(g, m, z, h, radius, center, thickness):
    """Sweep a rolled section around the chair. Keep the cut ends planar."""
    profile = arc_rect(thickness, h, min(thickness * 0.35, h * 0.35), 2)
    rings = []
    for i in range(-8, 9):
        a = i * 0.055
        # Ease the two shoulders of the broad rails into the uprights.
        inset = min(h * 0.09, 0.018) * (i / 8) ** 8
        ring = []
        for dr, dz in profile:
            r = radius + dr
            height = z + dz * (1 - 2 * inset / h)
            ring.append((r * sin(a), r * cos(a) + center + (height - 0.765) * 0.168, height))
        rings.append(ring)
    g.skin(m, rings)


def napkins(g, wood, x, y, z, h):
    g.rounded(wood, x, y, z + h / 2, 0.103, 0.052, h, 0.009, 0.003, 2)
    for i in range(4):
        v = y + (i - 1.5) * 0.008
        points = []
        for j in range(7):
            u = (j - 3) * 0.014
            fold = 0.0025 * (-1) ** j
            points.extend([(x + u, v, z + h - 0.001),
                           (x + 1.08 * u, v + fold, z + h + 0.025 + i * 0.005 + u * 0.07)])
        front = [(j, j + 2, j + 3, j + 1) for j in range(0, 12, 2)]
        g.add(paper, points, front)
        g.add(paper, [(a, b + 0.0004, c) for a, b, c in points], [f[::-1] for f in front])


def furniture():
    g = Form()
    # Bow-backed ash chairs with tapered feet and a shallow steam bend.
    for sx in (-1, 1):
        for sy in (-1, 1):
            g.rod(oak, (sx * 0.209, sy * 0.216, 0.024), (sx * 0.182, sy * 0.173, 0.453), 0.024, 8, 0.034, flat_caps=True)
            g.turn(carbon, sx * 0.209, sy * 0.216, [(0, 0.021), (0.039, 0.022)], 8, flat_caps=True)
        g.box(oak, sx * 0.181, 0, 0.399, 0.041, 0.398, 0.067)
        g.rod(oak, (sx * 0.18, 0.164, 0.411), (sx * 0.194, 0.246, 0.873), 0.032, 8, 0.025, flat_caps=True)
        g.box(natural, 0, sx * 0.178, 0.404, 0.384, 0.037, 0.068)
    # Roll the piping into the upholstery instead of burying another slab
    # in the seat. Keep both load-bearing faces and the 486 mm sit height.
    cushion = [
        (0.426, 0.019), (0.431, 0.008), (0.439, 0.002), (0.447, 0),
        (0.457, 0), (0.459, -0.002), (0.461, -0.002), (0.463, 0),
        (0.475, 0.004), (0.483, 0.011), (0.486, 0.021),
    ]
    rings = [
        [(x, y - 0.024, z) for x, y in arc_rect(0.428 - 2 * d, 0.406 - 2 * d, 0.055 - d, 3)]
        for z, d in cushion
    ]
    g.skin(seat, rings)
    for z, h in ((0.566, 0.041), (0.765, 0.178)):
        curved_back(g, natural, z, h, 0.454, -0.207, 0.036)
    for side in (-1, 1):
        g.rod(teak, (side * 0.196, -0.195, 0.21), (side * 0.196, 0.195, 0.21), 0.016, 8)
        for z in (0.72, 0.81):
            # Recess each pin along the rail normal. A fixed Y offset would
            # leave up to 44 mm of exposed shank on this raked back.
            a = side * 0.427
            y = -0.207 + (z - 0.765) * 0.168
            head = (0.433 * sin(a), y + 0.433 * cos(a), z + 0.0005)
            root = (0.461 * sin(a), y + 0.461 * cos(a), z - 0.004)
            g.rod(bronze, head, root, 0.006, 8, 0.004, flat_caps=True)
    chair = install(g, "Seat   /   curved ash, rose cushion", seating, -1.33, -4.412, 0, pi)
    g = Form()
    # Fold the paper fan out of the slot instead of stacking boxes.
    g.turn(wood_tray, 0, 0, [(0, 0.128), (0.009, 0.141), (0.018, 0.144),
                             (0.022, 0.14), (0.018, 0.132)], 16, flat_caps=True)
    napkins(g, panelling, 0.027, 0.063, 0.018, 0.088)
    for x, m in ((0.082, iron), (0.027, porcelain)):
        g.turn(porcelain, x, -0.039, [(0.018, 0.019), (0.021, 0.022), (0.06, 0.024), (0.071, 0.018)],
               12, caps=(True, False), flat_caps=True)
        g.turn(silver, x, -0.039, [(0.071, 0.018), (0.074, 0.021), (0.084, 0.019), (0.086, 0.015)],
               12, caps=(False, True), flat_caps=True)
        for i in range(4):
            a = tau * i / 4
            cx, cy = x + 0.009 * cos(a), -0.039 + 0.009 * sin(a)
            g.add(m, [(cx + 0.0016 * cos(j * tau / 6), cy + 0.0016 * sin(j * tau / 6), 0.0863)
                      for j in range(6)], [tuple(range(6))])
    g.turn(porcelain, -0.062, -0.014, [(0.018, 0.028), (0.049, 0.051), (0.074, 0.042)],
           16, caps=(True, False), flat_caps=True)
    g.turn(steel, -0.062, -0.014, [(0.074, 0.042), (0.076, 0.044), (0.08, 0.038)], 16, caps=(False, False))
    g.turn(porcelain, -0.062, -0.014, [(0.08, 0.038), (0.092, 0.019), (0.095, 0.007), (0.103, 0.01)],
           16, caps=(False, True), flat_caps=True)
    g.rod(silver, (-0.08, -0.013, 0.092), (-0.122, 0.005, 0.105), 0.0021, 8)
    tray = install(g, "Setting   /   porcelain & folded linen", accents, -1.33, -3.597, 0.773)
    g = Mesh()
    g.turn(iron, 0, 0, [(0, 0.257), (0.018, 0.241), (0.052, 0.064), (0.09, 0.029), (0.684, 0.029), (0.702, 0.173)],
           flat_caps=True, caps=(True, False))
    g.turn(oak, 0, 0, [(0.702, 0.505), (0.726, 0.575), (0.739, 0.58)], 48, flat_caps=True, caps=(True, False))
    g.turn(
        blonde, 0, 0,
        [(0.739, 0.58), (0.743, 0.585), (0.752, 0.586), (0.765, 0.584), (0.771, 0.579), (0.773, 0.572)],
        48, flat_caps=True, caps=(False, True),
    )
    table = install(g, "Table   /   round maple", seating, -1.33, -3.597)
    positions = [(-1.33, -3.597), (0.379, -2.488), (1.855, -3.612)]
    for s in (-1, 1):
        for i in range(6):
            x = (4.256 + 2.34 * i) * s
            for y in (-3.952, -1.639):
                if s < 0 and i == 5 and y > -2:
                    continue
                positions.append((x, y))
    round_tables.extend(positions)
    for i, (x, y) in enumerate(positions):
        if i:
            model = place(table, "Table   /   round maple", x, y)
            if i == 1:
                model.scale = (0.78, 0.78, 1)
            place(tray, "Setting   /   porcelain & folded linen", x, y, 0.773, rng.uniform(-0.23, 0.23))
        for j in range(4):
            if (not i and j == 3) or (i == 1 and j in (1, 3)):
                continue
            if (i, j) in ((0, 0), (2, 2)):
                continue
            # Keep a passage beside the paired chairs at both doorways.
            if (round(x, 3), j) in {(1.855, 0), (1.855, 3), (4.256, 2), (-6.596, 2), (-8.936, 0)}:
                continue
            if y > -2 and j == 1:
                # Main walkway between the gallery stair and café tables.
                continue
            if round(x, 3) == 4.256 and y < -3 and j == 3:
                continue
            a = j * pi / 2 + rng.uniform(-0.094, 0.094)
            r = 0.673 if i == 1 else rng.uniform(0.794, 0.839)
            place(chair, "Seat   /   dining hall", x + r * cos(a), y + r * sin(a), 0, a - pi / 2)
    # Long tables on the raised gallery.
    g = Form()
    g.rounded(oak, 0, 0, 0.707, 2.749, 0.924, 0.086, 0.083, 0.008)
    g.rounded(blonde, 0, 0, 0.761, 2.89, 0.991, 0.034, 0.132, 0.012)
    for side in (-1, 1):
        g.box(teak, side * 1.104, 0, 0.343, 0.136, 0.638, 0.664)
        g.box(panelling, side * 1.104, 0, 0.045, 0.242, 0.804, 0.09)
    long_table = None
    for x in banquets:
        if long_table:
            place(long_table, "Gallery   /   banquet table", x, 1.622, H)
        else:
            long_table = install(g, "Gallery   /   banquet table", seating, x, 1.622, H)
        for s in (-1, 1):
            place(tray, "Setting   /   banquet service", x + s * 0.787, 1.625, H + 0.778)
            for dx in (-0.956, -0.32, 0.32, 0.956):
                place(chair, "Seat   /   gallery", x + dx, 1.622 + s * 0.777, H, 0 if s == 1 else pi)


def planters():
    # Low divided planters keep the ordering aisle clear behind the banquettes.
    g = Mesh()
    g.box(teak, 0, 0, 0.233, 1.09, 0.285, 0.462)
    g.box(cream, 0, 0, 0.326, 1.107, 0.31, 0.368)
    g.box(natural, 0, 0, 0.489, 1.14, 0.343, 0.067)
    g.box(carbon, 0, 0, 0.525, 1.082, 0.265, 0.022)
    for i in range(138):
        x = rng.uniform(-0.497, 0.497)
        y = rng.uniform(-0.1, 0.1)
        z = rng.uniform(0.569, 0.892)
        a = rng.uniform(0, tau)
        r = rng.uniform(0.071, 0.163)
        end = (x + r * cos(a), y + r * sin(a), z + r * 0.365)
        g.rod(darkleaf, (x, y, 0.518), (x, y, z), 0.0032, 4)
        g.add(
            leaf if i % 3 else darkleaf,
            [
                (x, y, z),
                (x + 0.48 * r * cos(a) + 0.042 * sin(a), y + 0.48 * r * sin(a) - 0.042 * cos(a), z + 0.029),
                end,
                (x + 0.48 * r * cos(a) - 0.042 * sin(a), y + 0.48 * r * sin(a) + 0.042 * cos(a), z + 0.019),
                (x + 0.6 * r * cos(a), y + 0.6 * r * sin(a), z + 0.064),
            ],
            [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)],
        )
    pot = None
    for x in (-12.835, -11.693, -8.928, -6.234, -5.092, 4.37, 7.056, 8.199, 10.888, 14.14, 15.281):
        if pot:
            place(pot, "Fresh herbs   /   divider", x, 2.948, H)
        else:
            pot = install(g, "Fresh herbs   /   divider", accents, x, 2.948, H)


wood_tray = mat("Café • serving tray", "a05f36", 0.51)
furniture()
planters()


def menu_cards():
    # Backlit acrylic menu panels with their own miniature plated illustrations.
    cards = [
        ("Garden curry", leaf, carrot),
        ("Pasta", cherry, cherry),
        ("Bento", blackboard, oak),
        ("Soup", natural, cream),
        ("Salad", leaf, darkleaf),
        ("Breakfast", cherry, carrot),
    ]

    def card(index, x, y, z, w, h):
        title, colour, main = cards[index % len(cards)]
        g = Mesh()
        g.box(paper, x, y, z, w, 0.018, h)
        g.box(colour, x, y - 0.012, z + h * 0.035, w * 0.921, 0.008, h * 0.857)
        g.box(wood_tray, x, y - 0.013, z - 0.434 * h, w * 0.668, 0.011, 0.063 * h)

        # Low relief with an open back. A shallow fan preserves the curved
        # highlight on the printed plate without buried ellipsoid halves.
        def print_layer(m, u, v, depth, rx, rz, n):
            centre = (x + w * u, y - depth, z + h * v)
            ring = [(centre[0] + w * rx * cos(tau * i / n), y - 0.0155,
                     centre[2] + h * rz * sin(tau * i / n)) for i in range(n)]
            lip = [(a, y - depth + 0.001, c) for a, _, c in ring]
            g.add(m, ring + lip + [centre],
                  [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] +
                  [(n + i, n + (i + 1) % n, 2 * n) for i in range(n)])

        print_layer(porcelain, 0, 0, 0.021, 0.359, 0.251, 28)
        print_layer(main, -0.018, 0, 0.025, 0.234, 0.151, 20)
        print_layer(cream, 0.102, 0.053, 0.029, 0.146, 0.109, 16)
        for j in range(9):
            a = j * tau / 9
            print_layer([leaf, cherry, carrot][j % 3], 0.194 * cos(a) - 0.033, 0.129 * sin(a),
                        0.033, 0.031, 0.026, 8)
        for j in range(3):
            print_layer(paper, (j - 1) * 0.071, 0.01, 0.037, 0.009, 0.039, 8)
        # Two small stand-offs seat each menu on its own rail or backing.
        if y > 4:
            mount = 4.36 if y < 4.4 else (4.471 if y < 4.45 else 4.56)
            for side in (-1, 1):
                u = x + side * 0.39 * w
                v = z + 0.409 * h
                g.rod(gold, (u, y - 0.02, v), (u, mount, v), 0.009, 10)
                g.rod(bronze, (u, y + 0.009, v), (u, mount, v), 0.016, 10)
        else:
            g.rod(gold, (x, y - 0.042, z + 0.48 * h), (x, y + 0.02, z + 0.48 * h), 0.011, 10)
        install(g, "Counter   /   plated menu card", accents)
        label(title, x, y - 0.019, z + 0.349 * h, w * 0.121, porcelain)
        label("SET   " + str(index + 1), x, y - 0.021, z - 0.332 * h, w * 0.081, porcelain)

    for i in range(5):
        card(i, 6.218 + 0.709 * i, 4.413, 1.86, 0.639, 0.879)
    for i in range(4):
        card(i + 2, 2.975 + i * 0.747, 4.312, 2.246, 0.539, 0.369)
    card(4, 2.597, 4.476, 3.011, 0.677, 0.431)
    card(1, 5.376, 4.476, 3.011, 0.817, 0.489)
    card(5, X - 1.467, Y - 1.552, 1.343, 0.319, 0.449)
    card(2, X + 1.467, Y + 1.078, 1.455, 0.319, 0.257)
    # Mount both stand-offs on the 450 mm pier clear of the kitchen door.
    card(3, -3.015, 4.476, 1.913, 0.338, 0.411)
    # Touchscreen ordering point and angled payment reader.
    g = Mesh()
    g.box(steel, 1.922, 4.002, 0.656, 0.413, 0.386, 0.752)
    g.box(carbon, 1.922, 4.001, 1.351, 0.572, 0.254, 0.763)
    g.box(paper, 1.922, 3.866, 1.436, 0.504, 0.021, 0.47)
    g.box(blackboard, 1.922, 3.851, 1.614, 0.486, 0.017, 0.091)
    g.box(steel, 1.922, 3.764, 1.099, 0.47, 0.317, 0.066)
    g.box(iron, 1.922, 3.782, 1.166, 0.219, 0.131, 0.094)
    g.box(steel, 1.922, 3.698, 1.167, 0.177, 0.041, 0.016)
    for i in range(3):
        for j in range(2):
            g.box([carrot, leaf, cherry][i], 1.816 + 0.211 * j, 3.852, 1.252 + 0.11 * i, 0.185, 0.015, 0.08)
    install(g, "Order point   /   menu and payment reader", kitchen, y=0.183, bev=0.005)
    label("ORDER", 1.922, 4.022, 1.615, 0.058, paper)


menu_cards()


def cold_service():
    """Porcelain fruit bowls, cruets and plating supplies within arm’s reach."""
    g = Mesh()
    for i in range(5):
        a = tau * i / 5
        x = 0.469 * cos(a)
        y = 0.469 * sin(a)
        g.turn(porcelain, x, y, [(0, 0.09), (0.012, 0.122), (0.069, 0.183), (0.087, 0.196)], 24)
        for j in range(8):
            t = tau * j / 8
            g.ell(
                [carrot, cherry, cream, leaf, natural][i],
                x + 0.096 * cos(t),
                y + 0.096 * sin(t),
                0.093,
                0.044,
                0.045,
                0.047,
                8,
            )
        g.ell([carrot, cherry, cream, leaf, natural][i], x, y, 0.124, 0.058, 0.058, 0.058, 10)
        g.rod(silver, (x, y, 0.101), (x + 0.182 * cos(a), y + 0.182 * sin(a), 0.163), 0.005, 6)
    g.turn(trim, 0, 0, [(0.004, 0.099), (0.124, 0.155), (0.147, 0.151), (0.169, 0.164)], 24)
    for i in range(52):
        a = tau * i / 52
        x = rng.uniform(0.012, 0.218) * cos(a)
        y = rng.uniform(0.012, 0.218) * sin(a)
        z = rng.uniform(0.228, 0.462)
        g.rod(darkleaf, (0, 0, 0.146), (x, y, z), 0.0031, 5)
        g.ell(leaf if i % 2 else darkleaf, x, y, z, 0.037, 0.033, 0.061, 7)
    install(g, "Rotunda   /   seasonal salads and herb pot", accents, X, Y, H + 1.13)
    g = Form()
    for side in (-1, 1):
        x = side * 0.1345
        g.turn(
            steel, x, 0,
            [(0, 0.094), (0.009, 0.102), (0.063, 0.11), (0.194, 0.113), (0.27, 0.095), (0.343, 0.075)],
            flat_caps=True,
        )
        g.turn(carbon, x, 0, [(0.343, 0.081), (0.36, 0.081), (0.381, 0.052), (0.387, 0.047)], flat_caps=True)
        g.turn(lever, x, 0, [(0.384, 0.024), (0.395, 0.027), (0.399, 0.023)], 16, flat_caps=True)
        g.rod(lever, (x, -0.062, 0.296), (x, -0.139, 0.343), 0.015, 12, 0.024, flat_caps=True)
        # Return the lower end into the pot and leave space for a gloved hand.
        g.pipe(
            carbon,
            [(x + side * u, 0, z) for u, z in (
                (0.076, 0.318), (0.147, 0.304), (0.167, 0.284), (0.171, 0.254),
                (0.166, 0.165), (0.154, 0.143), (0.104, 0.132),
            )],
            0.014,
        )
    install(g, "Coffee   /   twin carafes", kitchen, -4.182, 4.065, 1.306)


cold_service()
