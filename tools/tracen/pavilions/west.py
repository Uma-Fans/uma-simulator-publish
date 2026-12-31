"""West grounds. The local soccer-field view fixes the fence, nets and light towers."""

from math import acos, cos, pi, sin, tau
from random import Random

from craft import (
    Mesh,
    bronze,
    collection,
    gold,
    instance,
    iron,
    ivory,
    lamp,
    mat,
    navy,
    oak,
    paving,
    seam,
    shade,
    sill,
    teak,
    tile,
    trim,
)
from joinery import Form, ash, chrome, maple
from mathutils import Vector
from pavilions import west_clubs as wc
from pavilions import west_fixtures as f
from teaching import reading_room

plant_tree = globals()["sources"]["garden"]["tree"]
grounds = collection("West   /   Playing field and club pavilions")
stadium = collection("Practice lawn and field markings", grounds)
equipment = collection("Goal nets, perimeter rigging and floodlights", grounds)
club = collection("West   /   Faculty and club pavilions", grounds)
planting = collection("West   /   Approach gardens", grounds)
rng = Random(1001)
center = (-127.5, 36.0, 0.0)

grass = [
    mat("Football turf • " + name, main, 0.9, grain=2.76, other=alt, bump=0.029)
    for name, main, alt in [("north pass", "36742a", "65a934"), ("south pass", "387e32", "70ad35")]
]
paint = mat("Touchline chalk", "f1f6d3", 0.86, grain=14, other="e3ebc9", bump=0.028)
green = mat("Ball-stop • enamel", "178355", 0.44, 0.34)
windbreak = mat("Ball-stop • windscreen", "257f5e", 0.86, grain=42, other="42875c", bump=0.006)
wire = mat("Ball-stop • galvanized steel", "bcc9c8", 0.49, 0.38)
cord = mat("Ball-stop • knotted cord", "538775", 0.81)
net = mat("Goal nets • nylon", "dce9e1", 0.66)
beam = mat("Tower • reflectors", "e7f8ff", 0.35, glow=0.1, night=8)

STUDIES = [
    ("pitch", "50   /   Practice pitch", (-133.4, 33.85, 1.43), (-86, 48.4, 1.43), 31, 0.021),
    ("pavilions", "51   /   Club path", (-110.6, 66.5, 1.65), (-101.15, 85.0, 1.65), 23.8, 0.097),
]


def field():
    lawn = Mesh()
    lawn.box(grass[0], 0, 0, 0.005, 84.6, 55.9, 0.035)
    for i in range(20):
        lawn.box(grass[i % 2], (i - 9.5) * 4.21, 0, 0.025, 4.21, 55.8, 0.012)
    lawn.finish("Practice field   /   striped turf", stadium, center)
    stripes = Mesh()

    def rule(x1, y1, x2, y2):
        stripes.box(paint, (x1 + x2) * 0.5, (y1 + y2) * 0.5, 0.033, abs(x2 - x1) + 0.116, abs(y2 - y1) + 0.116, 0.008)

    def arc(x, y, r, start=0, end=tau):
        n = max(12, round((end - start) * r * 2.6))
        pts = []
        for j in range(n + 1):
            a = start + (end - start) * j / n
            pts.extend([(x + d * cos(a), y + d * sin(a), 0.036) for d in (r - 0.061, r + 0.061)])
        stripes.add(paint, pts, [(i, i + 1, i + 3, i + 2) for i in range(0, 2 * n, 2)])

    rule(0, -24, 0, 24)
    arc(0, 0, 7.86)
    stripes.turn(paint, 0, 0, [(0.03, 0.145), (0.039, 0.145)], 20, smooth=False)
    for s in (-1, 1):
        rule(38 * s, -24, 38 * s, 24)
        rule(-38, 24 * s, 38, 24 * s)
        for half_width, depth in [(8.1, 5.0), (16.8, 13.6)]:
            X = (38 - depth) * s
            rule(X, -half_width, X, half_width)
            for t in (-1, 1):
                rule(X, t * half_width, s * 38, t * half_width)
        stripes.turn(paint, 28 * s, 0, [(0.03, 0.145), (0.039, 0.145)], 20, smooth=False)
        a = 0 if s < 0 else pi
        w = acos(3.6 / 7.86)
        arc(28 * s, 0, 7.86, a - w, a + w)
        for t in (-1, 1):
            b = a + s * t * pi / 4
            arc(38 * s, 24 * t, 0.88, b - pi / 4, b + pi / 4)
    stripes.finish("Practice field   /   painted boundaries", stadium, center)


def strand(g, material, a, b, radius, sides):
    """The ends of each cord terminate inside the frame or a crossing knot."""
    axis = (Vector(b) - Vector(a)).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    offsets = [radius * (u * cos(tau * i / sides) + v * sin(tau * i / sides)) for i in range(sides)]
    g.skin(material, [[Vector(end) + d for d in offsets] for end in (a, b)], caps=False)


def goal():
    frame = Form()
    # Official 7.32 m clear span, 2.44 m below the crossbar.
    frame.rod(trim, (0, -3.77, 2.535), (0, 3.77, 2.535), 0.06, 16)
    for s in (-1, 1):
        frame.rod(trim, (0, s * 3.72, 0.043), (0, s * 3.72, 2.535), 0.06, 16)
        frame.rod(trim, (1.96, s * 3.72, 0.075), (0.85, s * 3.72, 2.517), 0.032)
        for z, length in ((0.074, 1.96), (2.508, 0.85)):
            frame.rod(trim, (0, s * 3.72, z), (length, s * 3.72, z), 0.033)
            if s == 1:
                frame.rod(trim, (length, -3.72, z), (length, 3.72, z), 0.032)

    # Vertical and transverse cords share the same knots. The rear net
    # bows away from the straight end braces and sags across the opening.
    def meshpoint(i, j):
        u, v = i / 60, j / 20
        tension = 4 * u * (1 - u)
        x = 1.96 - 1.11 * v + 0.21 * tension * (1 - abs(2 * v - 1))
        return x, (u - 0.5) * 7.44, 0.075 + 2.442 * v - 0.037 * tension * v

    for i in range(61):
        x, y, z = meshpoint(i, 20)
        strand(frame, net, (0.024, y, 2.51), (x, y, z), 0.005, 5)
        for j in (0, 10):
            strand(frame, net, meshpoint(i, j), meshpoint(i, j + 10), 0.005, 5)
    for i in range(0, 60, 4):
        for j in range(1, 21):
            strand(frame, net, meshpoint(i, j), meshpoint(i + 4, j), 0.005, 5)
        for k in range(1, 7):

            def crown(t, k=k):
                x, y, z = meshpoint(t, 20)
                return x * k / 7, y, 2.51 + (z - 2.51) * k / 7

            strand(frame, net, crown(i), crown(i + 4), 0.005, 5)
    for side in (-1, 1):
        y = side * 3.72
        for j in range(1, 20):
            x, _, z = meshpoint(0, j)
            strand(frame, net, (0, y, z), (x, y, z), 0.005, 5)
        for i in range(1, 17):
            x = 1.96 * i / 17
            h = min(2.513, 0.075 + (1.96 - x) * 2.442 / 1.11)
            strand(frame, net, (x, y, 0.075), (x, y, h), 0.005, 5)
        # Bolted shoes and horizontal pegs at the two stanchions.
        for x in (0, 1.96):
            frame.turn(wire, x, y, [(0.031, 0.118), (0.061, 0.119), (0.073, 0.087)], 16, flat_caps=True)
            for dx in (-0.076, 0.076):
                frame.turn(iron, x + dx, y, [(0.057, 0.013), (0.078, 0.013)], 6, smooth=False)
        # Flanged socket and a capped crossbar. Keep the ironwork on
        # the back of the post, away from the mouth of the goal.
        frame.turn(wire, 0, y, [(2.36, 0.062), (2.37, 0.068), (2.46, 0.068), (2.47, 0.062)], 16, flat_caps=True)
        frame.rod(trim, (0, y, 2.535), (0, side * 3.79, 2.535), 0.069, 16, flat_caps=True)
        frame.rod(wire, (0, side * 3.789, 2.535), (0, side * 3.801, 2.535), 0.055, 16, 0.046, flat_caps=True)
        for sign in (-1, 1):
            frame.rod(iron, (0.055 * sign, y, 2.415), (0.076 * sign, y, 2.415), 0.014, 6, flat_caps=True)
        # Align the returns of the hooks with real weft rows.
        for j in range(2, 20, 2):
            z = meshpoint(0, j)[2]
            hook = [(0.054, y, z - 0.019)]
            hook.extend((0.08, y + 0.019 * sin(a * pi / 4), z - 0.019 * cos(a * pi / 4)) for a in range(7))
            frame.pipe(wire, hook, 0.007, 6)
    for i in range(2, 60, 2):
        y = meshpoint(i, 20)[1]
        hook = [(0.045, y, 2.516)]
        hook.extend((0.076, y + 0.019 * sin(a * pi / 4), 2.51 + 0.019 * cos(a * pi / 4)) for a in range(7))
        frame.pipe(wire, hook, 0.007, 6)
    obj = frame.finish("East goal   /   tied backstop", equipment, (-89.5, 36.0, 0))
    instance(obj, "West goal   /   tied backstop", (-165.5, 36.0, 0), pi)


def fence():
    """Tensioned upper cords and wire diagonals over a padded windbreak."""
    post = Mesh()
    post.turn(wire, 0, 0, [(0.04, 0.129), (1.89, 0.129), (2.0, 0.098), (7.6, 0.093), (7.69, 0.056)], 16)
    post.turn(green, 0, 0, [(0.036, 0.146), (1.82, 0.146), (1.857, 0.129)], 16)
    for z in (0.13, 1.75, 7.334, 7.58):
        post.turn(wire, 0, 0, [(z, 0.165), (z + 0.063, 0.165)], 16)
    pole = post.finish("Ball-stop • mast", equipment, (-169.65, 8.2, 0.0))
    for d, count in [(8.43, 10), (55.6 / 7, 7)]:
        bay = Form()
        # Stop inside each 146 mm radius mast, clear of the perpendicular
        # panel at the four corners. Both returns remain behind the sleeve.
        bay.box(windbreak, d / 2, 0, 0.704, d - 0.06, 0.049, 1.341)
        bay.box(green, d / 2, 0, 1.388, d - 0.09, 0.085, 0.063)
        bay.rod(wire, (0, -0.087, 1.798), (d, -0.087, 7.39), 0.023, 7)
        bay.rod(wire, (d, 0.07, 1.798), (0, 0.07, 7.39), 0.022, 7)

        def sag(t):
            return 0.229 * 4 * t * (1 - t)

        for i in range(16):
            t = i / 16
            u = (i + 1) / 16
            bay.rod(wire, (t * d, 0, 7.545 - sag(t)), (u * d, 0, 7.545 - sag(u)), 0.027, 7)
        # Full physical net, not an alpha card. Each eight-metre bay uses one linked mesh.
        for i in range(1, 49):
            t = i / 49
            strand(bay, cord, (d * t, 0, 1.396), (d * t, 0, 7.545 - sag(t)), 0.005, 4)
        for i in range(34):
            z = 1.56 + i * 0.174
            strand(bay, cord, (0, 0, z), (d, 0, z), 0.005, 4)
        proto = None
        for s in (-1, 1):
            for i in range(count):
                if count == 10:
                    at = (-169.65 + i * d, 36 + s * 27.8, 0)
                    angle = 0.0
                else:
                    at = (-127.5 + s * 42.15, 8.2 + i * d, 0)
                    angle = pi / 2
                if at != (-169.65, 8.2, 0) and not (i == 0 and s < 0):
                    instance(pole, "Ball-stop • mast", at)
                if count == 10 and s == 1 and i == 8:
                    # Open double leaves face the covered connection to the pavilions.
                    door = Mesh()
                    for offset in (0, d - 2.31):
                        door.box(windbreak, offset + 1.155, 0, 0.705, 2.31, 0.079, 1.35)
                        door.box(green, offset + 1.155, 0, 2.12, 2.31, 0.093, 0.107)
                    for x in (2.31, d - 2.31):
                        door.box(green, x, 0, 1.44, 0.138, 0.188, 2.88)
                        door.box(green, x, 1.0, 2.371, 0.09, 2.01, 0.09)
                        door.box(green, x, 1.0, 0.818, 0.09, 2.01, 1.27)
                        door.box(green, x, 2.0, 1.241, 0.09, 0.09, 2.35)
                        for k in range(8):
                            door.rod(wire, (x, 0.246 * k, 1.38), (x, 0.246 * k, 2.35), 0.019, 6)
                        for z in (0.462, 1.918):
                            door.turn(wire, x, 0.136, [(z - 0.115, 0.047), (z + 0.115, 0.047)], 12)
                            door.turn(green, x, 0.136, [(z - 0.091, 0.058), (z + 0.086, 0.058)], 12)
                            door.box(green, x, 0.218, z, 0.121, 0.207, 0.079)
                        door.box(green, x, 0.997, 1.453, 0.109, 2.067, 0.086)
                        door.rod(wire, (x, 0.207, 2.311), (x, 1.781, 1.488), 0.014, 7)
                    door.box(green, d / 2, 0, 2.88, d, 0.16, 0.18)
                    door.rod(wire, (0, 0, 7.545), (d, 0, 7.545), 0.027)
                    for k in range(1, 48):
                        x = d * k / 48
                        door.rod(cord, (x, 0, 2.88), (x, 0, 7.545), 0.006, 4)
                    for k in range(1, 27):
                        z = 2.88 + k * 0.173
                        door.rod(cord, (0, 0, z), (d, 0, z), 0.006, 4)
                    door.finish("Open access gates   /   north touchline", equipment, at)
                    continue
                if proto is None:
                    proto = bay.finish("Tensioned net   /   ball-stop", equipment, at, angle)
                else:
                    instance(proto, "Tensioned net   /   ball-stop", at, angle)
    instance(pole, "Ball-stop • mast", (-85.35, 63.8, 0))


def light_towers():
    rig = Mesh()
    rig.turn(shade, 0, 0, [(0, 0.4), (0.36, 0.4), (0.43, 0.31)], 16)
    rig.turn(sill, 0, 0, [(0.42, 0.209), (1.33, 0.185), (10.35, 0.117), (11.24, 0.114)], 14)
    rig.box(iron, 0, 0, 11.12, 2.38, 0.093, 0.115)
    for s in (-1, 1):
        rig.rod(sill, (0, 0, 10.33), (s * 0.93, 0, 11.1), 0.057, 8)
    for i in range(4):
        x = (i - 1.5) * 0.572
        rig.box(sill, x, 0.03, 11.376, 0.536, 0.279, 0.444)
        rig.box(beam, x, -0.132, 11.38, 0.426, 0.076, 0.369)
        for j in range(4):
            rig.box(wire, x, -0.175, 11.24 + 0.089 * j, 0.47, 0.019, 0.022)
    proto = None
    for s in (-1, 1):
        for x in (-157.0, -131.0, -95.0):
            y = 36.0 + s * 28.945
            if proto is None:
                proto = rig.finish("Floodlight • four luminaires", equipment, (x, y, 0), pi, bevel=0.009)
            else:
                instance(proto, "Floodlight • four luminaires", (x, y, 0), pi if s < 0 else 0)
            lamp("Pitch spill", equipment, (x, y - s * 0.49, 11.0), 0, 1250, (0.79, 0.89, 1), 2.2, "AREA")

    instance(proto, "Floodlight • east post", (-84.62, 54.22, 0), -pi / 2)
    lamp("Pitch spill", equipment, (-85.0, 54.22, 11.0), 0, 1250, (0.79, 0.89, 1), 2.2, "AREA")


field()
goal()
fence()
light_towers()

# The aerial shows four staggered lab pavilions and a second row of three.
# The club terrace follows the closer summer clubroom view.

gilt = mat("West • blonde cypress", "dbab61", 0.54, grain=10, other="bd8638", bump=0.003)
frost = mat("West • drawn drapes", "5177a0", 0.38, 0.09, grain=7, other="95b2ce", night=0.6)

wicker = mat("West • garden canvas", "f1e3c9", 0.81)

hedge = globals()["sources"]["garden"]["hedge"]
place = globals()["sources"]["garden"]["place"]


def plant_row(x0, x1, y, scale=0.95):
    count = max(1, round((x1 - x0) / 0.78))
    for i in range(count):
        plant = place(
            "Azalea border",
            rng.choice(hedge),
            planting,
            (x0 + (i + 0.5) * (x1 - x0) / count, y, 0),
            rng.uniform(0, tau),
        )
        plant.scale = (1.0, 1.0, scale * rng.uniform(0.9, 1.1))


def chair():
    g = Mesh()
    for x in (-0.347, 0.347):
        for s in (-1, 1):
            g.rod(gilt, (x, -s * 0.41, 0), (x, s * 0.35, 0.645), 0.03, flat_caps=True, foot_z=-0.0015)
        g.rod(gilt, (x, -0.04, 0.23), (x, 0.49, 1.01), 0.024)
        g.box(oak, x, 0.01, 0.658, 0.058, 0.71, 0.047)
        g.rod(bronze, (x - 0.055, 0.022, 0.34), (x + 0.055, 0.022, 0.34), 0.025)
    g.box(wicker, 0, -0.13, 0.376, 0.642, 0.504, 0.032)
    g.add(
        wicker,
        [(x, y, z) for y, z in ((0.098, 0.38), (0.485, 0.985)) for x in (-0.325, 0.325)],
        [(0, 1, 3, 2)],
    )
    return g


def cypress_wing(g):
    """The blue club block has a clear room either side of a structural slab."""
    x = -2.91
    g.box(sill, x, 0, 0.218, 6.585, 6.571, 0.436)
    g.box(f.pine, x, 0, 0.459, 6.582, 6.568, 0.045)
    for h in (3.446, 7.086):
        for z, w, d, m, t in (
            (-0.119, 6.565, 6.654, iron, 0.094),
            (0, 6.624, 6.716, trim, 0.194),
            (0.137, 6.662, 6.719, seam, 0.114),
            (0.237, 6.791, 6.821, trim, 0.11),
        ):
            g.box(m, x, 0, h + z, w, d, t)
    g.box(f.pine, x, 0, 3.749, 6.561, 6.619, 0.022)
    # The roof's low curb is capped with hand-folded zinc and twelve seams.
    g.box(f.verdigris, x, 0, 7.385, 6.637, 6.71, 0.049)
    for i in range(13):
        g.box(seam, x + (i - 6) * 0.528, 0, 7.418, 0.021, 6.658, 0.023)
    for z, h, high in [(0.4815, 2.801, False), (3.76, 3.16, True)]:
        front = [(-1.89, 2.142, 0.318 if high else 1.863, 2.863 if high else 2.538, "window")]
        if not high:
            front.append((1.938, 2.033, 0, 2.609, "entry"))
        f.wall(g, (x, -3.138), 6.481, z, h, front, f.satin, trim if high else f.satin)
        f.wall(
            g,
            (x, 3.138),
            6.481,
            z,
            h,
            [(-1.524, 2.496, 0.861, 2.549, "window"), (1.524, 2.496, 0.861, 2.549, "window")],
            f.satin,
            trim,
            pi,
        )
        f.wall(
            g,
            (-6.051, 0),
            6.08,
            z,
            h,
            [(-1.319, 2.18, 0.861, 2.519, "window"), (1.34, 2.18, 0.861, 2.519, "window")]
            if high
            else [(-2.02, 1.291, 0.86, 2.496, "window")],
            f.satin,
            trim,
            -pi / 2,
        )
        f.wall(
            g,
            (0.231, 0),
            6.08,
            z,
            h,
            [(2.164, 1.526, 0, 2.715, "entry")] if high else [],
            f.satin,
            f.satin,
            pi / 2,
        )
        for s in (-1, 1):
            if high or s == 1:
                g.box(teak, x, 3.007 * s, z + 0.066, 6.091, 0.073, 0.132)
            g.box(teak, -6.041, 3.196 * s, z + h - 0.063, 0.195, 0.22, 0.132)
        for i in range(23):
            xx = -6 + i * 0.278
            if xx < -3.671:
                span = (z, z + 0.31 if high else z + 1.844)
            elif xx < -2.021 or xx > 0.101:
                span = (z, z + h)
            else:
                continue
            if not high:
                g.box(sill, xx, -3.243, sum(span) / 2, 0.017, 0.042, span[1] - span[0])
    for i in range(12):
        g.box(gilt, -0.952, -3.277, 3.902 + i * 0.245, 2.259, 0.112, 0.218)
    for i in range(3):
        xx = -3.325 + i * 0.539
        g.box(gilt, xx, -3.548, 3.8, 0.169, 0.581, 7.327)
        g.box(maple, xx, -3.847, 3.805, 0.108, 0.025, 7.314)
        g.box(sill, xx, -3.548, 0.126, 0.23, 0.654, 0.245)
    g.box(f.verdigris, -0.991, -3.839, 3.211, 2.341, 1.257, 0.102)
    for xx in (-1.872, -0.152):
        g.rod(chrome, (xx, -3.39, 3.911), (xx, -4.38, 3.232), 0.023)
        g.box(sill, xx, -4.358, 3.265, 0.057, 0.121, 0.021)
    g.box(navy, -0.976, -4.487, 3.034, 2.34, 0.066, 0.321)
    f.label(g, trim, "CLIMAX   CUP", -0.976, -4.522, 3.057, 0.14, 1.642)
    g.box(gold, -0.976, -4.521, 2.934, 1.969, 0.011, 0.013)
    for i in range(2):
        x = -5.394 + 1.132 * i
        g.rounded(trim, x, -3.545, 1.026, 1.024, 0.583, 0.738, 0.042, 0.013)
        for xx in (x - 0.276, x + 0.276):
            g.box(sill, xx, -3.488, 0.626, 0.052, 0.603, 0.078)
            g.rod(sill, (xx, -3.236, 0.272), (xx, -3.721, 0.612), 0.021)
        g.rod(iron, (x - 0.093, -3.836, 1.04), (x - 0.093, -3.858, 1.04), 0.301, 36)
        for j in range(16):
            a = tau * j / 16
            g.rod(
                chrome,
                (x - 0.093, -3.879, 1.04),
                (x - 0.093 + 0.294 * cos(a), -3.879, 1.04 + 0.294 * sin(a)),
                0.007,
                5,
            )
        for j in range(7):
            g.arch(sill, x - 0.093, -3.87, 1.04, 0.054 + 0.039 * j, 0.054 + 0.039 * j, 0.008, 0.009, 30, 0, tau)
        g.rod(chrome, (x - 0.093, -3.859, 1.04), (x - 0.093, -3.896, 1.04), 0.052, 16)
        for j in range(9):
            g.box(sill, x + 0.334, -3.842, 0.776 + 0.047 * j, 0.137, 0.019, 0.012)
        g.box(f.blue, x + 0.337, -3.848, 1.251, 0.131, 0.018, 0.059)
    # Drawn blue curtains have closed top pleats, a gathered waist and a broad hem.
    for s in (-1, 1):
        pts = []
        for j in range(17):
            t = j / 16
            for i in range(33):
                u = i / 32
                w = 0.463 + 0.362 * t * t + 0.319 * abs(t - 0.322)
                pts.append((-4.798 + s * (1.089 - u * w), -2.898 + 0.043 * cos(10 * pi * u + t), 4.089 + 2.562 * t))
        g.add(frost, pts, [(i, i + 1, i + 34, i + 33) for i in range(len(pts) - 33) if i % 33 < 32], True)
        g.box(gilt, -4.798 + s * 0.882, -2.898, 4.99, 0.583, 0.102, 0.075)


def club_porch(g):
    # Deck boards stop at the lounge threshold. Opening the sliders also opens
    # the route to the separate exterior stair between both roofs.
    x = 6.852
    # A shallow dark joint between adjacent planks, including at the turn.
    g.slab(iron, -1.9145, 11.5865, -5.6545, -3.3475, 0.177, 0.478)
    for j in range(11):
        g.box(maple, 4.836, -5.536 + j * 0.216, 0.4115, 13.503, 0.209, 0.14)
    # Bearers run up to the sill under the slatted entrance deck.
    g.slab(teak, 0.4245, 11.5915, -3.3475, -1.54, 0.438, 0.478)
    for i in range(8):
        g.box(maple, 6.008, -3.165 + i * 0.215, 0.4115, 11.167, 0.208, 0.14)
    for bolt_x in (-1.76, 1.244, 2.638, 6.272, 10.95):
        for j in range(11):
            g.turn(bronze, bolt_x, -5.536 + j * 0.216, [(0.473, 0.008), (0.482, 0.008)], 7)
    g.box(teak, 4.836, -5.613, 0.222, 13.513, 0.119, 0.403)
    g.box(teak, -1.046, -3.298, 0.411, 1.842, 0.029, 0.141)
    for j in range(3):
        y = -6.571 + j * 0.368
        top = 0.16 + j * 0.161
        g.box(teak, 3.492, y + 0.017, top * 0.5 - 0.012, 4.154, 0.368, top - 0.048)
        for dx in (-1.971, 1.971):
            g.turn(bronze, 3.492 + dx, y, [(top - 0.012, 0.011), (top + 0.002, 0.012)], 8)
        g.box(iron, 3.492, y - 0.142, top + 0.0005, 4.286, 0.014, 0.002)
    for j in range(3):
        g.rounded(ash, 3.492, -6.571 + j * 0.368, 0.135 + j * 0.161, 4.339, 0.371, 0.05, 0.018, 0.007)
    for xx in (-1.77, 1.97, 2.494, 6.433, 11.313):
        g.box(sill, xx, -4.23, 0.149, 0.231, 0.244, 0.298)
    g.box(teak, x, 1.082, 0.207, 8.903, 5.245, 0.414)
    g.box(f.pine, x, 1.082, 0.448, 8.88, 5.267, 0.067)
    f.wall(
        g,
        (x, -1.45),
        8.861,
        0.4815,
        3.228,
        [(-2.329, 3.263, 0, 2.708, "entry"), (1.383, 3.259, 0.241, 2.708, "window")],
        oak,
        navy,
    )
    f.wall(g, (x, 3.589), 8.861, 0.4815, 3.228, [(-1.909, 2.976, 0.866, 2.617, "window")], oak, trim, pi)
    f.wall(g, (2.523, 1.073), 4.844, 0.4815, 3.228, [], oak, teak, -pi / 2)
    f.wall(g, (11.178, 1.073), 4.844, 0.4815, 3.228, [(0, 3.16, 0.899, 2.566, "window")], oak, trim, pi / 2)
    for j in range(16):
        z = 0.593 + j * 0.201
        for x1, x2 in ((2.45, 2.851), (6.199, 6.561), (9.907, 11.289)):
            g.slab(gilt, x1, x2, -1.65, -1.548, z - 0.09, z + 0.09)
        if j > 12:
            for xx in (4.527, 8.227):
                g.box(gilt, xx, -1.599, z, 3.366, 0.1, 0.181)
    for j in range(2):
        g.box(navy, 8.227, -1.489, 0.884 + 0.215 * j, 3.166, 0.044, 0.068)
    g.box(navy, 7.066, 0.023, 3.84, 9.551, 7.729, 0.264)
    g.box(f.verdigris, 7.066, 0.023, 4.029, 9.691, 7.928, 0.165)
    for i in range(17):
        g.box(f.satin, 7.066 + 0.557 * (i - 8), 0.023, 4.123, 0.027, 7.922, 0.026)
    for xx in (2.375, 6.429, 11.455):
        g.box(sill, xx, -3.41, 2.117, 0.137, 0.137, 3.264)
        g.box(f.glow, xx, -2.75, 3.684, 0.379, 0.589, 0.068)
    f.stair(g, 1.337, -3.054, 1.773, 0.4815, 3.2785, 4.529, 19)
    g.box(shade, 1.331, 2.366, 3.663, 1.832, 1.792, 0.194)
    for xx in (0.486, 2.106):
        g.box(sill, xx, 3.019, 1.782, 0.126, 0.135, 3.564)
    f.barrier(g, 2.194, 1.47, 2.194, 3.201, 3.76)
    f.barrier(g, 0.371, 3.201, 2.194, 3.201, 3.76)


def tool_shed(g):
    g.box(tile, -7.484, -0.757, 0.071, 2.571, 4.013, 0.142)
    f.wall(g, (-7.484, -2.798), 2.611, 0.142, 2.31, [(0, 2.173, 0, 2.309, "entry")], f.satin, sill)
    g.box(f.satin, -8.711, -0.784, 1.292, 0.137, 3.858, 2.341)
    g.box(f.satin, -7.458, 1.211, 1.292, 2.621, 0.155, 2.341)
    for y in (-2.792, 1.193):
        g.polygon(f.satin, [(-8.794, 2.452), (-6.097, 2.452), (-7.435, 3.541)], y, 0.189)
    g.box(f.satin, -7.452, -0.755, 2.481, 2.624, 4.077, 0.083)
    for s in (-1, 1):
        pts = [(-7.437, 3.538), (-7.437 + s * 1.51, 2.319), (-7.437 + s * 1.51, 2.443), (-7.437, 3.661)]
        g.polygon(f.verdigris, pts[::s], -0.776, 4.556)
        for j in range(8):
            y = -2.966 + j * 0.616
            g.rod(seam, (-7.437, y, 3.665), (-7.437 + s * 1.51, y, 2.451), 0.017, 6)
    g.box(ivory, -7.457, -3.021, 2.543, 1.383, 0.089, 0.285)
    f.label(g, navy, "用具倉庫", -7.457, -3.067, 2.54, 0.156)
    g.turn(f.glow, -7.502, -0.721, [(2.417, 0.126), (2.456, 0.126)], 14)


def plans_and_coffee(s):
    s.part(cypress_wing, rounding=0.006)
    s.part(club_porch, rounding=0.004)
    s.part(tool_shed, rounding=0.006)
    # Upper tactics room and a downstairs changing room overlooking the porch.
    z = 0.4815
    for xx in (-4.383, -1.719):
        s.part(f.team_lockers, xx, 2.66, z)
        s.part(f.slat_bench, xx, 1.342, z, 0, 0.0015)
    s.part(wc.kit_hooks, 0.089, -0.994, 1.831, -pi / 2)
    s.part(f.drinks, -4.471, 1.342, z + 0.478)
    s.part(f.tall_shelves, -5.557, -1.419, z, pi / 2, 0)
    s.part(f.soccer_ball, -3.059, 1.088, z + 0.112, 0.231)
    s.part(f.soccer_ball, -3.451, 1.007, z + 0.112, 0.71)
    s.part(f.slat_bench, -3.344, -1.516, z, 0, 0.0015)
    s.lit(-3.026, 0.211, 3.283, 227, mount=0.066)
    s.part(f.tall_shelves, -7.421, 0.841, 0.142, 0, 0)
    s.part(f.marker_cone, -8.119, -1.421, 0.142)
    s.part(f.marker_cone, -8.123, -1.75, 0.142)
    s.part(f.marker_cone, -8.082, -1.138, 0.142)
    lamp("Store bulb", s.c, s.p(-7.467, -0.793, 2.314), 35, 48, (1, 0.84, 0.62), 0.18)
    z = 3.76
    s.part(f.tactics, -3.267, 2.412, z)
    s.part(f.workbench, -2.959, -0.725, z)
    for dx in (-0.641, 0.641):
        s.stool(-2.959 + dx, -1.61, z, pi + 0.046 * dx)
        s.stool(-2.959 + dx, 0.102, z, -0.054 * dx)
    s.work(-3.516, -0.946, z + 0.8, 0.082, 1)
    s.part(wc.screen_station, -2.413, -0.692, z + 0.8, 0, 0)
    s.part(wc.articulated_lamp, -3.951, -0.521, z + 0.8)
    s.green(-5.179, 2.417, z, 3, 1.584)
    s.part(f.tall_shelves, -0.417, -1.28, z, -pi / 2, 3)
    s.lit(-3.213, -0.673, 6.914, 214)
    s.lit(-2.545, 1.591, 6.914, 127)
    # Cedar lounge with conversation seating around a pair of low tables.
    z = 0.4815
    s.part(f.canteen, 4.489, 3.121, z)
    s.part(f.long_settee, 8.515, 2.737, z)
    s.part(f.long_settee, 10.363, 0.927, z, -pi / 2)
    s.part(f.long_settee, 6.705, 0.917, z, pi / 2)
    s.part(f.workbench, 8.497, 0.878, z, 0, scale=0.667)
    s.part(f.drinks, 8.821, 0.796, z + 0.534)
    s.work(8.117, 0.977, z + 0.534, -0.084, 2)
    s.part(wc.landscape, 4.556, 3.441, z + 1.981, 0, 0)
    s.part(wc.woven_rug, 8.481, 0.938, z)
    s.part(f.tall_shelves, 3.079, 0.441, z, pi / 2, 3)
    s.green(5.776, -0.543, z, 1, 1.537)
    s.green(10.339, -0.778, z, 2, 1.33)
    s.lit(4.623, 0.893, 3.706, 154, mount=0.002)
    s.lit(8.446, 0.932, 3.706, 211, mount=0.002)
    s.part(f.workbench, 7.634, -4.586, z, 0, scale=0.376)
    s.part(reading_room._tray, 7.634, -4.586, z + 0.301)
    for x in (-9.4, -7.5, -5.58, -3.46, -1.431, 0.411, 6.39, 8.351, 10.344):
        s.part(f.cottage_border, x, -7.187 + 0.55 * cos(x) if x < 1 else -7.265, 0.003, 0.027 * x)
    s.part(wc.foliage_tray, 10.443, -4.974, z, 0, 1)


def club_terrace():
    x, y = -104, 84
    s = f.Site(club, "Climax Cup   /   Team rooms and cedar lounge", (x, y, 0))
    plans_and_coffee(s)
    seat = chair().finish("Terrace • deck chair", club, (x + 6.624, y - 4.66, 0.483), -0.43)
    instance(seat, "Terrace • deck chair", (x + 8.792, y - 4.463, 0.483), 0.39)
    plant_row(x + 6.19, x + 11.51, y - 6.48, 1.17)
    plant_row(x - 6.61, x - 2.41, y - 4.831, 1.27)
    for off in (-7.06, 12.351):
        lamp("Walk light", club, (x + off, y - 6, 3.88), 0, 166, (1, 0.79, 0.5), 0.36)
        model = globals()["sources"]["garden"]["street_head"]
        place("Garden lantern", model, club, (x + off, y - 6, 3.94))
    paving_stones = Mesh()
    for i in range(7):
        for j in range(2):
            paving_stones.box(tile, 2.54 + j * 1.83, -7.373 - i * 1.178, 0.02, 1.716, 1.059, 0.079)
    paving_stones.finish("Clubhouse • terrace approach", club, (x, y, 0), bevel=0.023)


def grounds_plan():
    paths = Mesh()
    paths.slab(paving, -164, -84, 66.19, 69.79, -0.022, 0.047)
    paths.slab(paving, -130, -125, 69.79, 160, -0.028, 0.047)
    paths.slab(paving, -125, -84, 113.17, 116.83, -0.022, 0.047)
    paths.slab(tile, -100.94, -96.89, 63.8, 66.19, -0.01, 0.041)
    for yy in [79, 100, 121, 142]:
        paths.slab(tile, -143.49, -130, yy - 9.35, yy - 6.62, -0.03, 0.0385)
    for yy in [103, 126, 148]:
        paths.slab(tile, -125, -103, yy - 11.22, yy - 8.92, -0.02, 0.041)
    for x in (-130.076, -124.924):
        for y1, y2 in ((70.12, 90.161), (93.636, 111.335), (117.283, 131.332), (134.447, 156.67)):
            if x < -130:
                y1 += 2.35
            elif y2 > 150:
                y1 += 4.908
            for k in range(int(y2 - y1)):
                paths.box(shade, x, y1 + k + 0.501, 0.042, 0.146, 0.992, 0.097)
    for x in (-115.717, -93.757):
        for k in range(6):
            paths.box(ivory, x + k * 1.118, 69.841, 0.047, 1.107, 0.119, 0.084)
    paths.finish("West • campus paths", club)
    for i in range(13):
        plant_tree(-165.37, 71.25 + i * 6.905, rng.uniform(9.4, 12.1), 233 + i, group=planting)
    for i in range(9):
        plant_tree(-109.6 + i * 2.9, 157.42, rng.uniform(7.0, 9.26), 245 + i, group=planting)
    for x in (-134.74, -120.63):
        for i in range(4):
            plant_tree(x, 79.6 + 21 * i, rng.uniform(8.81, 10.78), round(x) + i, group=planting)
    for i in range(7):
        plant_tree(-79.83, 11.0 + 6.62 * i, rng.uniform(9.28, 12.74), 333 + i, hero=i % 2 == 0, group=planting)
    for x, y, h in [
        (-116.0, 87.5, 9.0),
        (-89.91, 86.54, 10.0),
        (-88.46, 100.1, 8.8),
        (-88.98, 123.27, 11.2),
        (-88.23, 138.0, 9.5),
        (-118.3, 106.24, 8.96),
    ]:
        # Keep the original crown when moving the tree away from the porch.
        seed = -188 if y == 86.54 else round(3.0 * x + y)
        plant_tree(x, y, h, seed, hero=y < 95, group=planting)


DISTRICT_VIEWS = [
    ("touchline", "Football dugout", (-122.314, 57.46, 1.251), (-119.205, 62.106, 1.069), 30),
    ("clubhouse", "Climax Cup terrace", (-115.03, 65.55, 1.252), (-101.35, 85.02, 1.492), 26, 0.062),
    ("clubroom", "Team briefing", (-105.084, 81.528, 5.243), (-107.548, 85.652, 4.948), 23),
] + wc.studies()
DISTRICT_REFS = {
    "clubhouse": "academy/outdoors/climax-cup-clubroom/climax-cup-clubroom-advanced-summer.png",
}

try:
    wc.houses(club)
    team = f.Site(stadium, "Football   /   Substitutes and training equipment")
    f.open_training(team)
    team.part(f.scoreboard, -105.392, 62.841, 0.031)
    wc.garden_paths(planting, globals()["sources"]["garden"])
    for yy in (103, 126, 148):
        plant_row(-112, -106, yy - 7.3)
        plant_row(-102, -96, yy - 7.3)
    club_terrace()
    grounds_plan()
finally:
    f.finish_type()
