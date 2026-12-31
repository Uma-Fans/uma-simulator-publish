"""A parked academy coach with the day cabin from vehicles/bus.

Local X runs from the rear bench to the nose. Positive Y is the kerb side,
so the driver's position is on the right when looking out of the windscreen.
"""

import itertools
from math import cos, pi, sin, tau

from craft import collection, glazing, instance, iron, lamp, mat, srgb
from joinery import Form, arc_rect, chrome
from teaching.teaching_wall import _Letterpress

ORIGIN = (-38, -7.8, 0.022)
DECK = 1.046
coach = collection("Travel   /   Tracen Academy coach")
body = collection("Coach   /   Bodywork, arches and hatches", coach)
chassis = collection("Coach   /   Wheelsets and frame", coach)
trim = collection("Coach   /   Glass, seals and equipment", coach)
interior = collection("Coach   /   Passenger cabin", coach)
cockpit = collection("Coach   /   Driver and stairwell", coach)
chairs = collection("Coach   /   Upholstery and seat belts", coach)
lights = collection("Coach   /   Interior lights", coach)
DISTRICT_VIEWS = [
    ("schoolbus", "Academy shuttle", (-26.964, -17.497, 1.742), (-37.508, -7.807, 1.743), 35, 0.018),
    ("coachseats", "On board", (-33.876, -7.672, 2.496), (-42.472, -7.703, 2.329), 16.75, 0.002),
]
DISTRICT_REFS = {"coachseats": "vehicles/bus/bus-day.png"}


def finish(name, base, rough=0.377, metal=0, **kwargs):
    return mat("Coach   /   " + name, base, rough, metal, **kwargs)


def point(x, y, z):
    return (ORIGIN[0] + x, ORIGIN[1] + y, ORIGIN[2] + z)


pearl = finish("Porcelain white", "f6f7ef", 0.206, 0.236)
blue = finish("Admiral blue", "20407c", 0.243, 0.267)
ice = finish("Glacier stripe", "6ab9e6", 0.231, 0.183)
gold = finish("Champagne trim", "e8b966", 0.232, 0.669)
seal = finish("Elastomer", "1b1f2d", 0.632)
shadow = finish("Polished black", "0d192c", 0.193, 0.24)
graphite = finish("Satin graphite", "383948", 0.31, 0.222)
tire = finish("Tread", "1c1d22", 0.73, grain=120, other="313133", bump=0.00083)
mirror = finish("Brightwork", "ced5e4", 0.124, 0.871)
head = finish("Headlight reflectors", "eafdff", 0.188, 0.395, glow=0.374, night=3.821)
stop = finish("Brake lenses", "bd2230", 0.224, 0.246, glow=0.134, night=1.416)
amber = finish("Turn signals", "fc8b2c", 0.17, 0.211, glow=0.132, night=0.349)
dome = finish("Opal diffuser", "fff7ed", 0.283, glow=4.431, night=5.63)
led = finish("Destination diodes", "ffe99b", 0.311, glow=0.414, night=3.249)
dayglass = glazing("Coach   /   Seaglass", "344a76", 0.716)
windshield = glazing("Coach   /   Laminated windshield", "658699", 0.804)
moulding = finish("Pale interior trim", "a5a4bd", 0.483)
roof = finish("Ceiling lining", "c0bed1", 0.643, grain=173, other="b4aec1", bump=0.00045)
recess = finish("Purple-grey cabin panels", "797795", 0.485)
floor = finish("Loop carpet", "554f62", 0.854, grain=234, other="6f697a", bump=0.0016)
velvet = finish("Ultramarine moquette", "4252af", 0.773, grain=216, other="6476e3", bump=0.0006)
tape = finish("Webbing", "202e6d", 0.853, grain=365, other="364790", bump=0.00041)
leather = finish("Royal blue vinyl", "2e3980", 0.457)
piping = finish("Royal cord", "5e76cc", 0.606)
curtain = finish("Gathered rose drapes", "df87ad", 0.791, grain=201, other="ec9bc5", bump=0.0004)
rose = finish("Rose tiebacks", "c77096", 0.536)


def twill():
    m = finish("Sky blue diagonal twill", "738ede", 0.774)
    n = m.node_tree.nodes
    link = m.node_tree.links.new
    surf = n.get("Principled BSDF")
    surf.inputs["Sheen Weight"].default_value = 0.133

    def node(typ, x, y):
        a = n.new("ShaderNode" + typ)
        a.location = x, y
        return a

    coord = node("TexCoord", -1326, 0)
    # All seat fabric is woven in the local panel frame. The bands continue
    # over the bulge of each roll and around the curved shoulders.
    width = node("VectorMath", -1127, 113)
    width.operation = "DOT_PRODUCT"
    width.inputs[1].default_value = (0.236, 0.945, 0.619)
    link(coord.outputs["Object"], width.inputs[0])
    repeat = node("Math", -907, 144)
    repeat.operation = "MULTIPLY"
    repeat.inputs[1].default_value = 21.6
    link(width.outputs["Value"], repeat.inputs[0])
    frac = node("Math", -727, 141)
    frac.operation = "FRACT"
    link(repeat.outputs[0], frac.inputs[0])
    stripe = node("ValToRGB", -539, 193)
    for j, (p, c) in enumerate(
        (
            (0.02, "6483d4"),
            (0.066, "99aceb"),
            (0.095, "728fdd"),
            (0.241, "728fdd"),
            (0.287, "8fa3e7"),
            (0.316, "6483d4"),
            (0.998, "6e8bdd"),
        )
    ):
        chip = stripe.color_ramp.elements[j] if j < 2 else stripe.color_ramp.elements.new(p)
        chip.position = p
        chip.color = srgb(c)
    link(frac.outputs[0], stripe.inputs[0])
    link(stripe.outputs[0], surf.inputs["Base Color"])
    tex = node("TexNoise", -621, -116)
    tex.inputs["Scale"].default_value = 387.3
    tex.inputs["Detail"].default_value = 2
    link(coord.outputs["Object"], tex.inputs[0])
    bump = node("Bump", -324, -134)
    bump.inputs["Strength"].default_value = 0.29
    bump.inputs["Distance"].default_value = 0.00051
    link(tex.outputs[0], bump.inputs["Height"])
    link(bump.outputs[0], surf.inputs["Normal"])
    return m


cloth = twill()


def rounded_side(g, m, x, y, z, w, h, t, r=0.012, e=0.003):
    k = len(g.v)
    g.rounded(m, 0, 0, 0, w, h, t, r, e)
    g.transform(k, lambda u, v, a: (x + u, y - a, z + v))


def recliner(g, side, driver=False):
    """One leaf of the 2+1 seating. Sculpted rolls are lofted over a shared shell."""
    dark = graphite if driver else leather
    light = recess if driver else cloth
    main = seal if driver else velvet
    for s in (-1, 1):
        g.box(graphite, 0.161, 0.14 * s, 0.024, 0.284, 0.048, 0.048)
        g.pipe(
            graphite,
            [
                (0.173, 0.141 * s, 0.032),
                (0.19, 0.141 * s, 0.259),
                (0.115, 0.153 * s, 0.339),
                (-0.011, 0.153 * s, 0.339),
            ],
            0.024,
        )
        g.rod(chrome, (0.052, 0.14 * s, 0.045), (0.052, 0.14 * s, 0.061), 0.014, 8)
    g.rounded(dark, 0.207, 0, 0.349, 0.499, 0.443, 0.098, 0.054, 0.012)
    g.rounded(light, 0.194, 0, 0.427, 0.503, 0.456, 0.154, 0.078, 0.059, 6)
    # A subtle cord wraps the front of the cushion.
    g.pipe(
        piping,
        [(x + 0.194, y, 0.449) for x, y in arc_rect(0.501, 0.453, 0.081, 6)] + [(0.4445, 0.1455, 0.449)],
        0.0025,
        5,
    )
    g.rounded(dark, 0.024, 0, 0.508, 0.227, 0.445, 0.127, 0.064, 0.021)

    def rake(x, y, z):
        return x - 0.134 * (z - 0.471), y, z

    k = len(g.v)
    # The top corners, back shell and upholstery are separate nested surfaces.
    g.panel(dark, -0.057, 0, 0.818, 0.464, 0.922, 0.101, 0.095, 0.023)
    g.panel(main, -0.015, 0, 0.894, 0.459, 0.794, 0.117, 0.101, 0.043)
    for s in (-1, 1):
        g.panel(light, 0.027, 0.164 * s, 0.744, 0.122, 0.558, 0.087, 0.057, 0.034)

    def nose(y, z):
        return 0.095 + 0.018 * (y / 0.215) ** 2 + 0.008 * cos(7.66 * (z - 0.534))

    for j in range(2):
        heights = (0.461, 0.754, 1.021)
        cols, rows = 24, 16
        verts = []
        for b in range(rows + 1):
            v = b / rows
            for a in range(cols + 1):
                u = a / cols * 2 - 1
                lo = heights[j] + 0.002
                hi = heights[j + 1] + (0.044 * u * u if j else 0)
                y = 0.221 * u
                z = lo + (hi - lo) * v
                inset = 0.032 * abs(u) ** 10 + 0.012 * abs(2 * v - 1) ** 7
                x = nose(y, z) + 0.013 * (1 - abs(v - 0.49)) - 0.005 * cos(7 * u) - inset
                verts.append((x, y, z))
        g.add(
            light,
            verts,
            [
                (q, q + 1, q + cols + 2, q + cols + 1)
                for q in range((cols + 1) * rows)
                if q % (cols + 1) != cols
            ],
            True,
        )
        # Wrap both seams onto the inner frame under the fabric.
        for b in (0, rows):
            row = verts[b * (cols + 1) : (b + 1) * (cols + 1)]
            g.add(
                light,
                row + [(0.033, y, z) for x, y, z in row],
                [(i, i + 1, i + cols + 2, i + cols + 1) for i in range(cols)],
                True,
            )
        # Returned side edges around each foam bolster.
        for a in (0, cols):
            sign = 1 if a else -1
            edge = verts[a :: cols + 1]
            rings = []
            for x, y, z in edge:
                rings.append(
                    [
                        (x, y, z),
                        (x - 0.005, y + 0.004 * sign, z),
                        (x - 0.015, y + 0.007 * sign, z),
                        (0.033, y + 0.006 * sign, z),
                        (0.019, y - 0.008 * sign, z),
                    ]
                )
            g.add(
                light,
                [v for ring in rings for v in ring],
                [(idx, idx + 1, idx + 6, idx + 5)[::sign] for idx in range(rows * 5) if idx % 5 != 4],
                True,
            )
    # A wide head roll rises above the swept shoulder seam.
    rings = []
    for z, w, d in (
        (1.012, 0.405, 0.095),
        (1.024, 0.44, 0.131),
        (1.061, 0.458, 0.151),
        (1.173, 0.457, 0.157),
        (1.231, 0.443, 0.149),
        (1.267, 0.402, 0.134),
        (1.286, 0.327, 0.096),
        (1.29, 0.294, 0.054),
    ):
        rings.append([(0.014 + x, y, z) for x, y in arc_rect(d, w, min(0.065, d * 0.49), 6)])
    g.skin(main, rings)
    g.pipe(
        dark,
        [(0.092 - 0.025 * u**6, 0.207 * u, 1.021 + 0.047 * u * u) for u in (i / 14 for i in range(-14, 15))],
        0.0026,
        7,
    )
    # Seat-side slot, woven restraint and cast tongue follow the upholstery.
    g.panel(seal, 0.092, 0.156 * side, 1.096, 0.091, 0.052, 0.021, 0.011, 0.003)
    g.panel(graphite, 0.106, 0.156 * side, 1.099, 0.076, 0.021, 0.012, 0.009, 0.002)
    strap = [
        (0.114, 0.156 * side, 1.099),
        (0.119, 0.155 * side, 1.05),
        (0.119, 0.157 * side, 0.95),
        (0.124, 0.153 * side, 0.751),
        (0.133, 0.15 * side, 0.648),
        (0.125, 0.151 * side, 0.498),
    ]
    web = [(x, y + i * 0.025, z) for x, y, z in strap for i in (-1, 1)]
    g.add(tape, web, [(k, k + 1, k + 3, k + 2) for k in range(0, len(web) - 2, 2)], True)
    g.panel(graphite, 0.137, 0.15 * side, 0.659, 0.071, 0.037, 0.014, 0.008, 0.003)
    g.panel(chrome, 0.131, 0.15 * side, 0.626, 0.049, 0.048, 0.01, 0.011, 0.002)
    g.panel(seal, 0.138, 0.15 * side, 0.622, 0.021, 0.021, 0.008, 0.005, 0.001)
    # The seat back has a folding tray with a finger latch.
    g.panel(recess, -0.104, 0, 0.849, 0.394, 0.294, 0.024, 0.03, 0.006)
    g.panel(dark, -0.119, 0, 0.977, 0.068, 0.038, 0.013, 0.014, 0.003)
    for s in (-1, 1):
        g.rod(chrome, (-0.112, 0.144 * s - 0.024, 0.711), (-0.112, 0.144 * s + 0.024, 0.711), 0.012, 8)
    if not driver:
        # Grip, fluted pockets and flexible rim sit below the folded tray.
        g.pipe(
            dark,
            [
                (-0.091, -0.124, 1.127),
                (-0.149, -0.115, 1.128),
                (-0.161, -0.082, 1.128),
                (-0.161, 0.082, 1.128),
                (-0.149, 0.115, 1.128),
                (-0.091, 0.124, 1.127),
            ],
            0.013,
            8,
        )
        for n in range(15):
            y = (n - 7) * 0.023
            g.rod(tape, (-0.116, y, 0.452), (-0.137, y, 0.629), 0.0033, 5)
        for n in range(6):
            z = 0.455 + n * 0.0347
            g.rod(tape, (-0.117 - n * 0.004, -0.165, z), (-0.117 - n * 0.004, 0.165, z), 0.0035, 5)
        g.pipe(
            piping,
            [
                (-0.096, -0.164, 0.611),
                (-0.139, -0.162, 0.632),
                (-0.143, 0, 0.636),
                (-0.139, 0.162, 0.632),
                (-0.096, 0.164, 0.611),
            ],
            0.007,
            7,
        )
    g.transform(k, rake)
    g.rounded(seal, 0.105, -side * 0.216, 0.489, 0.062, 0.041, 0.084, 0.01, 0.004)
    g.rounded(stop, 0.105, -side * 0.216, 0.536, 0.042, 0.033, 0.014, 0.004, 0.001)


def armrest(g):
    g.rod(graphite, (0.037, 0, 0.319), (0.037, 0, 0.609), 0.019)
    g.rod(graphite, (0.037, -0.05, 0.329), (0.037, 0.05, 0.329), 0.017, 10, flat_caps=True)
    # Stow the aisle arms at the hinge while boarding. The slim insert
    # clears the upholstery and its two broad faces still export as solids.
    start = len(g.v)
    rounded_side(g, leather, 0.199, 0, 0.594, 0.325, 0.154, 0.042, 0.035, 0.007)
    rounded_side(g, moulding, 0.191, 0, 0.569, 0.251, 0.091, 0.046, 0.02, 0.003)
    c, s = cos(85 * pi / 180), sin(85 * pi / 180)
    g.transform(
        start,
        lambda x, y, z: (
            0.056 + c * (x - 0.056) - s * (z - 0.6),
            y,
            0.6 + s * (x - 0.056) + c * (z - 0.6),
        ),
    )
    g.rod(chrome, (0.056, -0.026, 0.6), (0.056, 0.026, 0.6), 0.016, 10, flat_caps=True)


def cabin_seating():
    master = {}

    def seat(x, y, z, side, drive=False):
        key = side, drive
        if key not in master:
            g = Form()
            recliner(g, side, drive)
            if not drive:
                # Compact shell, recessed tray and shallow pan. Leave the
                # belt anchorage and all passenger reference points fixed.
                def shell(u, v, w):
                    if u < 0:
                        u *= 0.53
                    elif u > 0.22:
                        u = 0.22 + (u - 0.22) * 0.69
                    return u, v * 0.956, w

                g.transform(0, shell)
            master[key] = g.finish(
                "Driver   /   adjustable seat" if drive else "Coach   /   contoured moquette seat",
                cockpit if drive else chairs,
                point(x, y, z),
            )
        else:
            instance(master[key], "Coach   /   contoured moquette seat", point(x, y, z))

    arm = Form()
    armrest(arm)
    proto = arm.finish("Armrest   /   insert and pivot", chairs, point(2.725, -0.064, DECK))
    seat(4.292, -0.741, DECK, -1, True)
    for i in range(9):
        x = 2.725 - i * 0.878
        seat(x, -0.777, DECK, -1)
        seat(x, -0.321, DECK, 1)
        if i:
            instance(proto, "Armrest   /   nearside", point(x, -0.064, DECK))
        if i >= 2:
            seat(x, 0.777, DECK, 1)
            instance(proto, "Armrest   /   offside", point(x, 0.536, DECK))
    # The raised rear platform and the extra seat across the aisle.
    g = Form()
    g.box(floor, -5.146, 0, DECK + 0.092, 1.053, 2.321, 0.184)
    g.box(moulding, -4.616, 0, DECK + 0.091, 0.03, 2.298, 0.179)
    g.rounded(leather, -5.515, 0, DECK + 0.776, 0.123, 1.948, 1.293, 0.053, 0.027)
    g.rounded(leather, -5.25, 0, DECK + 0.365, 0.443, 2.003, 0.342, 0.052, 0.031)
    g.finish("Rear bench   /   raised plinth", interior, point(0, 0, 0))
    for i in range(4):
        seat(-5.397, (i - 1.5) * 0.47, DECK + 0.184, -1 if i < 2 else 1)


def wheel():
    g = Form()
    # Seven dark tread bands are separated by cut radial grooves.
    g.turn(
        tire,
        0,
        0,
        [
            (-0.164, 0.294),
            (-0.171, 0.416),
            (-0.159, 0.456),
            (-0.131, 0.483),
            (-0.095, 0.501),
            (0.121, 0.501),
            (0.156, 0.478),
            (0.18, 0.415),
            (0.177, 0.334),
            (0.17, 0.302),
        ],
        56,
    )
    for i in range(5):
        z = (i - 2) * 0.047
        g.turn(tire, 0, 0, [(z - 0.02, 0.497), (z - 0.016, 0.505), (z + 0.016, 0.505), (z + 0.02, 0.498)], 64)
    for i in range(62):
        a = tau * i / 62
        for s in (-1, 1):
            g.box(tire, 0.497 * cos(a), 0.497 * sin(a), 0.121 * s, 0.013, 0.028, 0.047, a)
    g.turn(seal, 0, 0, [(0.174, 0.374), (0.183, 0.378), (0.184, 0.369), (0.179, 0.364)], 48)
    g.turn(
        chrome,
        0,
        0,
        [
            (0.161, 0.324),
            (0.193, 0.325),
            (0.207, 0.314),
            (0.201, 0.297),
            (0.184, 0.29),
            (0.182, 0.229),
            (0.214, 0.201),
            (0.227, 0.169),
        ],
        48,
    )
    for i in range(10):
        a = tau * i / 10
        x, y = 0.251 * cos(a), 0.251 * sin(a)
        g.ell(graphite, x, y, 0.185, 0.039, 0.039, 0.012, 12)
        x, y = 0.156 * cos(a), 0.156 * sin(a)
        g.turn(mirror, x, y, [(0.222, 0.024), (0.247, 0.021), (0.251, 0.016)], 6, smooth=False)
        g.turn(seal, x, y, [(0.252, 0.009), (0.253, 0.009)], 8)
    g.turn(mirror, 0, 0, [(0.212, 0.114), (0.253, 0.116), (0.274, 0.096), (0.281, 0.076)], 24)
    g.turn(blue, 0, 0, [(0.278, 0.066), (0.284, 0.066)], 24)
    g.transform(0, lambda x, y, z: (x, -z, y))
    first = None
    for x in (-3.538, 3.408):
        for s in (-1, 1):
            a = 0 if s == -1 else pi
            if first is None:
                first = g.finish("Coach   /   steel wheel and tyre", chassis, point(x, s * 0.974, 0.505), a)
            else:
                instance(first, "Coach   /   steel wheel and tyre", point(x, s * 0.974, 0.505), a)


def bodywork():
    g = Form()
    g.box(graphite, -0.677, 0, 0.656, 9.772, 1.554, 0.711)
    g.box(graphite, 4.884, -0.275, 0.656, 1.354, 1.004, 0.711)
    g.box(floor, -0.744, 0, DECK - 0.014, 9.905, 2.363, 0.028)
    g.box(floor, 4.906, -0.518, DECK - 0.046, 1.395, 1.267, 0.092)
    g.box(floor, 5.549, 0.63525, DECK - 0.051, 0.201, 1.0395, 0.102)
    g.box(floor, 4.8285, 0.19275, DECK - 0.051, 1.24, 0.1545, 0.102)
    for x in (-3.538, 3.408):
        g.rod(graphite, (x, -1, 0.506), (x, 1, 0.506), 0.111, 12)
    for s in (-1, 1):
        # The lower aprons step around the two wheel wells and the entry.
        end = 4.228 if s == 1 else 5.481
        pts = [(-5.558, 0.264)]
        for x in (-3.538, 3.408):
            pts.extend(
                [(x - 0.56, 0.264)]
                + [(x + 0.56 * cos(a), 0.505 + 0.56 * sin(a)) for a in (pi - j * pi / 36 for j in range(37))]
                + [(x + 0.56, 0.264)]
            )
            g.arch(blue, x, 1.199 * s, 0.505, 0.558, 0.558, 0.061, 0.051, 36)
            for t in (-1, 1):
                g.box(blue, x + t * 0.591, 1.199 * s, 0.384, 0.061, 0.049, 0.241)
            g.arch(seal, x, 0.968 * s, 0.505, 0.526, 0.526, 0.029, 0.432, 36)
        pts.extend([(end, 0.264), (end, 1.488), (-5.558, 1.488)])
        g.polygon(pearl, pts, s * 1.14, 0.136)
        g.box(recess, (end - 5.556) / 2, 1.086 * s, 1.265, end + 5.541, 0.103, 0.409)
        g.box(moulding, (end - 5.556) / 2, 1.086 * s, 1.486, end + 5.546, 0.118, 0.071)
        g.box(shadow, (end - 5.556) / 2, 1.185 * s, 1.517, end + 5.537, 0.079, 0.083)
        # Access covers between the axles use inset black lines and flush handles.
        for i in range(3):
            x = (i - 1) * 1.745 - 0.063
            rounded_side(g, seal, x, s * 1.21, 0.746, 1.702, 0.847, 0.013, 0.034)
            rounded_side(g, pearl, x, s * 1.217, 0.746, 1.683, 0.826, 0.011, 0.035)
            rounded_side(g, shadow, x, s * 1.225, 0.591, 0.211, 0.067, 0.022, 0.024)
            rounded_side(g, chrome, x, s * 1.237, 0.598, 0.183, 0.018, 0.009, 0.006)
        for j in range(11):
            g.box(iron, -5.027, s * 1.215, 0.458 + 0.041 * j, 0.821, 0.014, 0.021)
        for x1, x2 in ((-5.565, -4.155), (-2.917, 2.787), (4.026, end)):
            if x2 > x1:
                g.box(blue, (x1 + x2) / 2, 1.223 * s, 0.287, x2 - x1, 0.017, 0.086)
        for x in (-4.581, -2.643, -0.458, 2.531, 4.096):
            rounded_side(g, amber, x, s * 1.235, 0.411, 0.112, 0.041, 0.019, 0.016)
        for h, m, dz in [(1.252, blue, 0.113), (1.335, gold, 0.019), (1.373, ice, 0.041)]:
            g.box(m, (end - 5.556) / 2, s * 1.227, h, end + 5.557, 0.013, dz)
        for x in (-5.522, end - 0.061):
            g.box(blue, x, s * 1.203, 2.244, 0.149, 0.086, 1.597)
    # Rounded nose and tail caps keep the tyres separate from the body panels.
    for s in (-1, 1):
        g.rounded(pearl, s * 5.539, 0, 0.863, 0.525, 2.423, 1.234, 0.171, 0.048, 8)
        g.rounded(blue, s * 5.611, 0, 0.382, 0.418, 2.446, 0.281, 0.161, 0.051, 7)
        g.rounded(shadow, s * 5.598, 0, 1.441, 0.404, 2.414, 0.13, 0.137, 0.018)
    g.panel(blue, -5.81, 0, 1.231, 2.012, 0.134, 0.036, 0.044, 0.011)
    for s in (-1, 1):
        # Split rear optic stacks and side reflectors.
        g.panel(shadow, -5.814, 0.956 * s, 0.894, 0.261, 0.849, 0.039, 0.099, 0.015)
        for i, m in enumerate([head, stop, amber, stop]):
            g.panel(m, -5.845, 0.956 * s, 0.614 + i * 0.188, 0.2, 0.153, 0.032, 0.052, 0.013)
        g.panel(shadow, 5.799, s * 0.81, 0.765, 0.617, 0.328, 0.084, 0.119, 0.031)
        for j in range(2):
            y = s * (0.654 + 0.228 * j)
            g.rod(chrome, (5.837, y, 0.769), (5.868, y, 0.769), 0.11, 30)
            g.rod(head, (5.865, y, 0.769), (5.883, y, 0.769), 0.087, 30)
            g.ell(head, 5.881, y, 0.769, 0.017, 0.072, 0.072, 16)
        g.panel(amber, 5.849, 1.037 * s, 0.765, 0.072, 0.156, 0.023, 0.021)
        g.panel(head, 5.816, s * 0.741, 0.375, 0.245, 0.076, 0.024, 0.038)
    for i in range(9):
        g.panel(shadow, -5.813, 0, 0.81 + 0.037 * i, 1.31, 0.019, 0.023, 0.007)
    g.panel(shadow, 5.806, 0, 0.777, 0.881, 0.441, 0.049, 0.098)
    for i in range(5):
        g.panel(chrome, 5.834, 0, 0.636 + i * 0.071, 0.772, 0.016, 0.018, 0.007)
    g.finish("Coach   /   monocoque, headlamps and luggage bays", body, point(0, 0, 0))
    wheel()


def glasswork():
    g = Form()
    # Single panes retain genuine external views. Their rounded corners nest
    # in rubber surrounds between the structural mullions.
    spans = [-5.528, -4.003, -2.424, -0.845, 0.734, 2.313, 4.154, 5.48]
    for s in (-1, 1):
        for left, right in itertools.pairwise(spans):
            if s > 0 and left > 4:
                continue
            x = (left + right) / 2
            w = right - left
            g.box(moulding, left, 1.146 * s, 2.221, 0.085, 0.14, 1.439)
            g.box(shadow, left, 1.212 * s, 2.218, 0.094, 0.026, 1.438)
            ring = arc_rect(w - 0.092, 1.294, 0.114, 6)
            g.add(dayglass, [(x + u, 1.183 * s, 2.213 + v) for u, v in ring], [tuple(range(len(ring)))[::-s]])
            for y, r, m in [(1.183, 0.026, seal), (1.117, 0.041, recess), (1.202, 0.017, shadow)]:
                g.pipe(m, [(x + u, y * s, 2.213 + v) for u, v in ring + [ring[0]]], r, 8)
            for dz in (-1, 1):
                g.box(shadow, x, s * 1.185, 2.211 + dz * 0.683, w, 0.07, 0.082)
            for dz in (-1, 1):
                for dx in (-1, 1):
                    g.box(
                        shadow, x + dx * (w * 0.5 - 0.083), s * 1.188, 2.214 + dz * 0.617, 0.093, 0.042, 0.123
                    )
        g.box(shadow, 0, 1.193 * s, 2.958, 11.231, 0.071, 0.192)
        g.box(blue, 0, 1.191 * s, 3.082, 11.361, 0.073, 0.075)
        for x in (-5.489, 5.452):
            g.box(shadow, x, 1.147 * s, 2.241, 0.139, 0.152, 1.531)
    for s in (-1, 1):
        ys = [i * 0.124 for i in range(-9, 10)]

        def pane(y, z, s=s):
            return (s * (5.789 - 0.093 * y * y - 0.081 * (z - 1.462)), y, z)

        pts = [pane(y, z) for y in ys for z in (1.43, 2.96)]
        g.add(windshield, pts, [(i, i + 2, i + 3, i + 1)[::s] for i in range(0, len(pts) - 2, 2)], True)
        for zz in (1.453, 2.933):
            g.pipe(seal, [pane(y, zz) for y in ys], 0.053)
        for t in (-1, 1):
            g.skin(
                shadow,
                [
                    [(xx + u, yy + v, z) for u, v in arc_rect(0.279, 0.251, 0.083, 7)]
                    for xx, yy, z in (pane(1.084 * t, 1.437), pane(1.084 * t, 2.944))
                ],
            )
        g.rounded(shadow, 5.572 * s, 0, 2.986, 0.37, 2.342, 0.249, 0.084, 0.018)
    for y in (-0.824, 0.737):
        g.pipe(iron, [(5.807, y, 1.441), (5.797, y + 0.159, 1.632), (5.754, y + 0.301, 1.994)], 0.016)
        g.rod(seal, (5.778, y + 0.404, 1.617), (5.731, y + 0.269, 2.31), 0.019)
    for s in (-1, 1):
        g.pipe(iron, [(5.564, s * 1.101, 2.727), (5.886, s * 1.181, 2.698), (5.933, s * 1.167, 2.544)], 0.024)
        g.panel(blue, 5.932, s * 1.126, 2.393, 0.178, 0.337, 0.084, 0.066, 0.028)
        g.panel(mirror, 5.887, s * 1.126, 2.393, 0.148, 0.316, 0.022, 0.05, 0.009)
    g.finish("Curved windscreen   /   passenger windows, seals and wipers", trim, point(0, 0, 0))


def ceiling():
    g = Form()

    def roofline(y):
        return 3.237 - 0.179 * (y / 1.2) ** 2

    def strip(m, coords):
        vs = [(x, y, z) for y, z in coords for x in (-5.716, 5.719)]
        g.add(m, vs, [(j, j + 1, j + 3, j + 2) for j in range(0, len(vs) - 2, 2)], True)

    top = [(-1.224, 3.068), (-1.216, 3.189), (-1.144, 3.306), (-1.019, 3.358)]
    top += [(i * 0.121, 3.438 - 0.081 * (i / 8.4) ** 2) for i in range(-8, 9)]
    top += [(1.019, 3.358), (1.144, 3.306), (1.216, 3.189), (1.224, 3.068)]
    strip(pearl, top)
    lining = [(k * 0.068, roofline(k * 0.068)) for k in range(-17, 18)]
    strip(roof, lining[::-1])
    for x in (-5.715, 5.718):
        pts = [(x, y, z) for y, z in top] + [(x, 1.221, 3.021), (x, -1.221, 3.021)]
        g.add(pearl, pts, [tuple(range(len(pts)))[:: 1 if x < 0 else -1]])
    for s in (-1, 1):
        g.rounded(moulding, 0, s * 1.015, 3.046, 11.285, 0.344, 0.275, 0.122, 0.083, 7)
        g.rod(recess, (-5.509, s * 0.962, 2.918), (5.436, s * 0.962, 2.918), 0.047)
        g.rod(chrome, (-5.504, s * 1.072, 2.867), (4.158, s * 1.072, 2.867), 0.015)
    # Baggage rack and four supports curve out of the upper liner.
    g.rounded(moulding, 0.65, -0.779, 2.945, 4.15, 0.526, 0.061, 0.039, 0.009)
    g.rounded(recess, 0.65, -0.779, 2.981, 4.123, 0.477, 0.014, 0.058, 0.004)
    g.rod(moulding, (-1.423, -0.525, 2.966), (2.723, -0.525, 2.966), 0.037)
    for x in (-1.343, -0.034, 1.337, 2.636):
        g.pipe(
            recess, [(x, -0.623, 2.952), (x, -0.607, 3.051), (x, -0.557, 3.169), (x, -0.513, 3.216)], 0.039, 9
        )
    for i in range(6):
        x = 3.474 - i * 1.532
        g.rounded(moulding, x, 0, 3.21, 0.563, 0.229, 0.031, 0.038, 0.007)
        g.rounded(dome, x, 0, 3.189, 0.494, 0.183, 0.021, 0.035, 0.008)
        lamp("Cabin light", lights, point(x, 0, 3.159), 19.6, 26, (1, 0.941, 0.887), 0.491, "AREA")
        for s in (-1, 1):
            # Supply grille and twin adjustable vents beneath the parcel rail.
            z = roofline(0.403)
            g.rounded(moulding, x, s * 0.403, z - 0.028, 0.503, 0.267, 0.039, 0.014, 0.004)
            for j in range(13):
                g.box(recess, x - 0.21 + j * 0.035, s * 0.403, z - 0.051, 0.009, 0.213, 0.006)
            g.box(recess, x, s * 1.017, 2.905, 0.238, 0.154, 0.021)
            for dx in (-0.053, 0.053):
                g.turn(seal, x + dx, s * 1.017, [(2.881, 0.033), (2.888, 0.044), (2.9, 0.041)], 12)
                g.turn(recess, x + dx, s * 1.017, [(2.88, 0.023), (2.883, 0.033)], 12)
        g.pipe(moulding, [(x - 0.751, y, z - 0.008) for y, z in lining], 0.009, 6)
    for x in (-2.379, 1.629):
        g.rounded(pearl, x, 0, 3.524, 2.641, 1.917, 0.29, 0.227, 0.083, 7)
        for s in (-1, 1):
            g.turn(iron, x + s * 0.69, 0, [(3.656, 0.516), (3.681, 0.538)], 30)
            for k in range(15):
                g.box(chrome, x + s * 0.69, 0, 3.695, 1.043, 0.023, 0.018, k * pi / 15)
            for j in range(13):
                rounded_side(
                    g, graphite, x - 0.917 + j * 0.154, s * 0.955, 3.548, 0.094, 0.082, 0.011, 0.01, 0.001
                )
    g.finish("Arched headlining   /   overhead rack, vents and rooftop plant", interior, point(0, 0, 0))


def drapes():
    for side in (-1, 1):
        for k, x in enumerate((-5.239, -4.003, -2.424, -0.845, 0.734, 2.313, 3.286)):
            g = Form()
            for j in (-1, 1):
                if (k == 0 and j < 0) or (k == 6 and j > 0):
                    continue
                pts = []
                rows, cols = 28, 23
                for n in range(rows + 1):
                    t = n / rows
                    z = 1.541 + 1.334 * t
                    w = 0.081 + 0.262 * abs(t - 0.452) ** 1.31 + 0.065 * t**6
                    for i in range(cols + 1):
                        u = i / cols
                        p = x + j * (u * w - 0.008)
                        d = (
                            1.035
                            + 0.014 * cos(u * 7 * pi + t * 0.873) * (0.392 + abs(t - 0.452) * 1.591)
                            - 0.019 * abs(t - 0.452)
                        )
                        pts.append((p, side * d, z + 0.011 * sin(u * 8 * pi) * (1 - t) ** 8))
                g.add(
                    curtain,
                    pts,
                    [
                        (a, a + 1, a + cols + 2, a + cols + 1)[:: -side * j]
                        for a in range(rows * (cols + 1))
                        if a % (cols + 1) != cols
                    ],
                    True,
                )
                g.rod(chrome, (x, side * 1.049, 2.853), (x + j * 0.238, side * 1.049, 2.853), 0.015)
                g.rounded(rose, x + j * 0.036, side * 1.036, 2.123, 0.109, 0.052, 0.074, 0.019, 0.004)
            g.finish("Curtain   /   gathered rose fabric", interior, point(0, 0, 0))


def vestibule():
    g = Form()
    # Four ascending tread noses behind the open folding entrance.
    for i in range(4):
        y = 1.213 - i * 0.241
        z = 0.248 + i * 0.1995
        g.box(graphite, 4.752, y - 0.126, z - 0.11, 1.049, 0.271, 0.22)
        g.box(floor, 4.752, y - 0.124, z, 1.042, 0.241, 0.037)
        g.box(amber, 4.752, y - 0.013, z + 0.016, 1.034, 0.029, 0.009)
        g.box(dome, 5.136, y + 0.009, z - 0.08, 0.121, 0.014, 0.038)
    for x in (4.187, 5.326):
        g.box(pearl, x, 0.751, 0.66, 0.102, 0.982, 0.81)
        g.box(seal, x, 1.201, 1.597, 0.074, 0.075, 2.608)
        g.pipe(
            chrome,
            [(x, 0.289, 1.044), (x, 0.289, 1.763), (x, 0.427, 1.824), (x, 1.107, 1.397), (x, 1.107, 0.717)],
            0.027,
        )
    for x in (4.086, 4.16):
        g.box(blue, x, 0.894, 0.815, 0.061, 0.546, 1.106)
        for y in (0.618, 1.162):
            g.box(shadow, x, y, 1.546, 0.058, 0.043, 2.509)
        g.box(dayglass, x, 0.891, 2.041, 0.022, 0.513, 1.407)
        g.box(shadow, x, 0.891, 2.752, 0.071, 0.583, 0.094)
    # Divider at the first single seat, with a grab loop towards the door.
    i = len(g.v)
    g.polygon(
        moulding,
        [(0.589, DECK), (1.133, DECK), (1.133, 1.973), (0.857, 1.973), (0.686, 1.836), (0.589, 1.836)],
        0,
        0.033,
    )
    g.transform(i, lambda y, x, z: (1.526 - x, y, z))
    g.pipe(
        chrome,
        [
            (1.546, 0.569, 1.067),
            (1.546, 0.569, 1.956),
            (1.546, 0.586, 2.001),
            (1.546, 0.821, 2.129),
            (1.546, 0.889, 2.144),
            (1.546, 1.106, 2.144),
            (1.546, 1.106, 1.448),
        ],
        0.016,
    )
    g.pipe(
        chrome,
        [
            (1.548, 0.742, 1.999),
            (1.856, 0.741, 1.999),
            (1.968, 0.789, 1.999),
            (2.079, 0.89, 2.001),
            (2.246, 0.948, 2.003),
            (2.583, 0.958, 2.003),
            (2.645, 1.062, 1.954),
            (2.645, 1.062, 1.455),
        ],
        0.018,
    )
    g.finish("Entry   /   folded leaves, aisle divider and boarding steps", cockpit, point(0, 0, 0))


def steering():
    g = Form()
    g.rounded(graphite, 5.262, -0.67, 1.319, 0.517, 0.881, 0.637, 0.141, 0.043)
    g.rounded(seal, 5.271, -0.663, 1.694, 0.666, 0.928, 0.201, 0.123, 0.046)
    g.panel(shadow, 4.934, -0.692, 1.723, 0.582, 0.136, 0.031, 0.034)
    for i in range(3):
        y = -0.697 + (i - 1) * 0.161
        g.rod(chrome, (4.941, y, 1.731), (4.911, y, 1.731), 0.063, 20)
        g.rod(shadow, (4.911, y, 1.731), (4.902, y, 1.731), 0.056, 20)
        for j in range(10):
            a = (j / 9 * 1.43 - 0.219) * pi
            g.rod(
                pearl,
                (4.897, y + 0.047 * cos(a), 1.731 + 0.047 * sin(a)),
                (4.897, y + 0.041 * cos(a), 1.731 + 0.041 * sin(a)),
                0.002,
                5,
            )
        g.rod(stop, (4.897, y, 1.731), (4.897, y - 0.032, 1.756), 0.003, 6)
    g.rod(graphite, (5.172, -0.692, 1.242), (4.836, -0.692, 1.757), 0.047)
    g.pipe(
        seal,
        [
            (
                4.811 + 0.166 * cos(i * tau / 38),
                -0.692 + 0.205 * sin(i * tau / 38),
                1.765 + 0.103 * cos(i * tau / 38),
            )
            for i in range(39)
        ],
        0.021,
        10,
    )
    g.ell(graphite, 4.811, -0.692, 1.765, 0.092, 0.086, 0.052, 12)
    for a in (pi / 2, pi, pi * 1.5):
        g.rod(
            graphite,
            (4.811, -0.692, 1.765),
            (4.811 + 0.166 * cos(a), -0.692 + 0.205 * sin(a), 1.765 + 0.103 * cos(a)),
            0.018,
        )
    for y in (-0.602, -0.812):
        g.box(seal, 4.976, y, 1.109, 0.126, 0.096, 0.044)
    # Mount the switch bank beside the fascia, away from the boarding
    # side of the driver's seat. Keep the wheel, pedals and entry intact.
    g.rounded(recess, 5.056, -0.217, DECK + 0.216, 0.412, 0.123, 0.432, 0.037, 0.014)
    for i in range(7):
        g.turn(
            (amber, seal, stop, seal, seal, ice, seal)[i],
            4.897 + i * 0.053,
            -0.211,
            [(1.476, 0.017), (1.5, 0.017)],
            10,
        )
    for x in (5.354, -5.279):
        g.rod(graphite, (x, 0, 3.196), (x, 0, 2.776), 0.017)
        g.panel(seal, x, 0, 2.77, 0.343, 0.159, 0.056, 0.044)
        g.panel(mirror, x - 0.031 if x > 0 else x + 0.031, 0, 2.77, 0.31, 0.136, 0.021, 0.036)
    g.finish("Driver   /   three-spoke wheel, dashboard, pedals and mirrors", cockpit, point(0, 0, 0))


def livery():
    g = Form()
    press = _Letterpress()
    try:

        def front(t, x, y, z, w, h, m=led):
            k = len(g.v)
            press.imprint(g, m, t, 0, 0, 0, w, h)
            direction = 1 if x > 0 else -1
            g.transform(k, lambda u, v, a: (x - direction * v, y + direction * u, z + a))

        g.panel(shadow, 5.753, 0, 2.874, 1.642, 0.32, 0.094, 0.058)
        front("トレセン学園", 5.806, 0, 2.878, 1.21, 0.151)
        for s in (-1, 1):
            g.panel(pearl, 5.841 * s, 0, 0.402, 0.543, 0.184, 0.051, 0.019)
            front("12 - 07", 5.871 * s, 0, 0.402, 0.364, 0.099, blue)
            front("TRACEN  ACADEMY", 5.839 * s, 0, 1.254, 1.262, 0.104, blue if s > 0 else pearl)
            # A longitudinal raked belt separates the Pearl and Admiral panels.
            k = len(g.v)
            g.rounded(blue, 0, -1.237, 0.937, 3.031, 0.017, 0.442, 0.008, 0.003)
            press.imprint(g, pearl, "TRACEN   ACADEMY", 0, 1.249, 0.983, 2.367, 0.179, face="en")
            press.imprint(g, gold, "トレセン学園", 0, 1.25, 0.798, 0.681, 0.081)
            g.arch(gold, -1.343, -1.246, 0.924, 0.085, 0.095, 0.027, 0.011, 22, pi, tau)
            for u in (-1, 1):
                g.box(gold, -1.343 + u * 0.098, -1.246, 0.962, 0.027, 0.011, 0.093)
            for i in range(3):
                x1 = -2.822
                x2 = -1.557
                h = 0.873 + i * 0.097
                pts = [(x1, h + 0.051), (x2, h - 0.102), (x2, h - 0.068), (x1, h + 0.097)]
                g.polygon((blue, ice, blue)[i], pts, -1.232, 0.007)
            if s > 0:
                g.transform(k, lambda x, y, z: (-x, -y, z))
    finally:
        press.close()
    g.finish("School crest   /   transfer lettering and destination blind", body, point(0, 0, 0))


bodywork()
glasswork()
ceiling()
vestibule()
steering()
livery()
cabin_seating()
drapes()
