"""Campus surroundings • residential lanes, blocks of flats and ridgelines.

Modelled scenery beyond the outer roads for the campus, rooftop and training views.
One linked mesh per city block, inexpensive ground cover and three separate 360°
contours, with loose metric footprints estimated from the aerial photograph.
"""

from math import cos, hypot, pi, sin, tau
from random import Random

import bpy
import numpy as np
from neighborhood import town_houses
from neighborhood import townscape as town

garden = globals()["sources"]["garden"]
Mesh, place, collection, rgb = (garden[k] for k in ("Mesh", "place", "collection", "rgb"))
scenery = collection("Surroundings   /   City and distant hills")
homes = collection("Residential streets", scenery)
blocks = collection("Apartments and parks", scenery)
hills = collection("Summer hills", scenery)


def finish(name, color, night=False, grain=None):
    mat = bpy.data.materials.new("Horizon • " + name)
    mat.diffuse_color = rgb(color)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    core = nodes.get("Principled BSDF")
    core.inputs["Base Color"].default_value = rgb(color)
    core.inputs["Roughness"].default_value = 0.81
    if night:
        mat["night"] = 0.78
        core.inputs["Emission Color"].default_value = rgb("ffdda2")
        core.inputs["Emission Strength"].default_value = 0.0
    if grain is not None:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.location = (-540, 200)
        mapping = nodes.new("ShaderNodeTexCoord")
        mapping.location = (-760, 200)
        link(mapping.outputs["Object"], noise.inputs["Vector"])
        noise.inputs["Scale"].default_value = 0.062
        noise.inputs["Detail"].default_value = 5.0
        noise.inputs["Roughness"].default_value = 0.69
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.location = (-325, 200)
        a, b = ramp.color_ramp.elements
        a.position, a.color = 0.24, rgb(color)
        b.position, b.color = 0.74, rgb(grain)
        link(noise.outputs["Fac"], ramp.inputs["Fac"])
        link(ramp.outputs[0], core.inputs["Base Color"])
    return mat


def palette(label, colors):
    return [finish(f"{label} {i + 1}", c) for i, c in enumerate(colors)]


stucco = palette("Limewash", ("ecdfcf", "d3d5cd", "e1d8cf", "c6c9cc", "c7b2a4", "b5bdc3"))
tile = palette(
    "Ridge tiles",
    ("455775", "496986", "58657b", "365b7a", "44485b", "626365", "567b79", "8c675d", "ab5754"),
)
leaf = palette("Alley maple", ("507c51", "61854f", "487746", "629755", "6b9a60", "839e5c"))
glazing = finish("Reflective glazing", "5a7488")
lit = finish("Living room windows", "69859a", night=True)
gutters = finish("Barge boards", "435562")
path = finish("Footpaths", "b4b7b3")
loam = town_houses.material("Front lawn", "577748", 0.93, grain=2.4, other="97a65c", bump=0.015)

stripe = finish("Road paint", "dfddce")
rng = Random(29713)


def roadside_tree(m, x, y, h, close=False, *, side_yard=False):
    """Forked deciduous trees with individual leaf sprays around shaded cores."""
    radial, blade = garden["radial"], garden["blade"]
    wood, greens = garden["bark"], garden["greens"]
    # Preserve the original planning stream (one variety and seven sets of
    # twenty samples). Changes to the leaf count cannot move the next house.
    variety = rng.randrange(3)
    branches = [[rng.random() for _ in range(20)] for i in range(7)]
    local = Random(branches[0][0])
    u = local.uniform
    phase = u(0, tau)
    centre = garden["Vector"]((x, y, 0))
    # A side garden has an eave on the right. Train its leader into the
    # wider gap on the left, leaving the trunk rooted on the plot boundary.
    lean = garden["Vector"]((-0.86 if side_yard else u(-0.22, 0.22), u(-0.16, 0.16), 0))
    spread = h * (0.23 if side_yard else u(0.247, 0.309))
    origin = centre + lean
    trunk = [centre, centre + radial(0, 0, 0.48), centre + 0.17 * lean + radial(0, 0, h * 0.32)]
    trunk.extend(centre + t * lean + radial(0, 0, h * z) for t, z in ((0.57, 0.47), (1, 0.64), (1, 0.87)))
    if close:
        m.tube(wood, trunk, [0.248, 0.161, 0.128, 0.093, 0.068, 0.028], 8, 0.074)
    else:
        m.tube(wood, trunk[::2] + trunk[-1:], [0.207, 0.136, 0.081, 0.032], 5)

    def spray(p, a, size, tone):
        # A staggered pair of rings and two pointed ends. The leaves run in
        # small opposing fans from these rings, including the shaded underside.
        start = len(m.v)
        points = [p + radial(a, 0.08 * size, -size), p + radial(a, 0.17 * size, size)]
        faces = []
        sides = 5 if close else 3
        for j in range(sides):
            b = a + tau * j / sides
            points.extend(
                p + radial(b + offset, size * u(0.69, 1.03), size * dz)
                for offset, dz in ((0, u(-0.68, -0.27)), (pi / sides, u(0.24, 0.72)))
            )
            k, n = 2 + j * 2, 2 + (j + 1) % sides * 2
            faces.extend([(0, n, k), (k, n, k + 1), (k + 1, n, n + 1), (1, k + 1, n + 1)])
        m.surface(greens[tone], [p.lerp(v, 0.73 if close else 0.78) for v in points], faces, True)
        count = 17 if close else 16
        for j in range(count):
            b = a + j * 2.4
            z = (2 * j + 1) / count - 1
            base = p + radial(
                b,
                size * (0.58 if close else 0.39) * (1 - z * z) ** 0.5,
                z * size * (0.54 if close else 0.405),
            )
            for k in range(4 if close else 1):
                angle = b + (-1 if k % 2 else 1) * u(0.16, 1.94 if close else 1.1)
                colour = min(6, max(0, round(tone + z + u(-0.46, 2.15))))
                blade(
                    m,
                    greens[colour],
                    base,
                    angle,
                    size * u(0.49, 0.79) * (1 if close else 1.17),
                    z * 0.32 + u(-0.8, 0.62),
                    u(-0.2, 0.2),
                    False,
                )
        if side_yard:
            for v in m.v[start:]:
                v.x = p.x + (v.x - p.x) * (0.806 if close else 0.56) / spread

    for i, samples in enumerate(branches):
        a = phase + 2.4 * i + 0.34 * samples[1]
        reach = (0.56 if i < 5 else 0.34 if i == 5 else 0.14) + samples[2] * 0.08
        height = h * (0.513 + i * 0.059 + samples[3] * 0.049)
        size = h * (0.089 + samples[4] * 0.031) * (1 if close else 1.38)
        tone = min(4, (variety + i) // 3)
        root = trunk[2 + i // 3]
        tip = origin + radial(a, reach * spread, height)
        if side_yard:
            tip.x = origin.x + reach * cos(a)
        if close:
            knee = root.lerp(tip, 0.56) + radial(a + 1.2, 0.117, -0.126)
            m.tube(wood, [root, knee, tip], [0.079, 0.049, 0.017], 5)
            fork = tip + radial(a + 2.18, size, size * u(0.23, 0.82))
            if side_yard:
                fork.x = origin.x + reach * cos(a + 0.73)
            m.tube(wood, [knee, fork], [0.041, 0.012], 4)
            spray(fork, a + 1.8, size * 0.88, tone + 1)
        else:
            m.tube(wood, [root, tip], [0.078, 0.02], 3)
        spray(tip, a, size, tone)


def bungalow(m, x, y, side, near):
    w, d = rng.uniform(6.85, 8.9), rng.uniform(7.36, 10.6)
    floors = rng.choice((1, 2, 2, 2, 2, 2, 3))
    h = floors * 2.93 + 0.43
    facade = rng.choice(stucco)
    roof = rng.choice(tile)
    # Draw the old site-level choices in order. Joinery has a separate local
    # seed so refinements never relocate another home or a street tree.
    lit_rooms = [[rng.random() < 0.28 for _ in range(2)] for _ in range(floors)]
    X = w * 0.5 + 0.49
    pitch = rng.uniform(1.31, 2.26)
    ridge = rng.choice((X * 0.39, X * 0.54, X, X))
    town_houses.build(m, x, y, w, d, h, floors, side, facade, roof, pitch, ridge, lit_rooms, near)


class Exterior(Mesh):
    """Only omit caps strictly enclosed by a second opaque block in this kit."""

    def __init__(self):
        super().__init__()
        self.solids = []

    def block(self, mat, center, size, angle=0.0):
        # Keep the complete plinth and path sections used to inspect each plot.
        # The foliage layer inside a window box is also a block. Its entire
        # loop stream carries wind coordinates, including the hidden base.
        if not angle and mat not in (town_houses.floor_tile, town_houses.sill, *town_houses.leaves):
            self.solids.append((len(self.f), *center, *size))
        super().block(mat, center, size, angle)

    def model(self, name):
        boxes = np.asarray(self.solids)
        lo = boxes[:, 1:4] - boxes[:, 4:] / 2
        hi = boxes[:, 1:4] + boxes[:, 4:] / 2
        # Leave 6 mm on every side, including the subsequent joint adjustment.
        # Face offsets in Mesh.block are -Z,+Z,-Y,+X,+Y,-X.
        low = lo[:, None, :] > lo + 0.006
        high = hi[:, None, :] < hi - 0.006
        buried = set()
        for axis, (bottom, top) in enumerate(((5, 3), (2, 4), (0, 1))):
            u, v = (axis + 1) % 3, (axis + 2) % 3
            fits = low[:, :, u] & high[:, :, u] & low[:, :, v] & high[:, :, v]
            # Faces over 3 m² can contribute two >1.5 m² triangles
            # to the daylight occluder list shared with the door index.
            small = (boxes[:, 4 + u] * boxes[:, 4 + v]) < 2.999
            for plane, face in ((lo, bottom), (hi, top)):
                inside = (plane[:, None, axis] > lo[:, axis] + 0.006) & (
                    plane[:, None, axis] < hi[:, axis] - 0.006
                )
                buried.update(int(i) + face for i in boxes[small & (fits & inside).any(axis=1), 0])

        self.f = [f for i, f in enumerate(self.f) if i not in buried]
        self.indices = [m for i, m in enumerate(self.indices) if i not in buried]
        self.smooth = [s for i, s in enumerate(self.smooth) if i not in buried]
        return super().model(name)


def residence_block(index, near=False):
    m = Exterior()
    m.block(path, (0, 0, 0.047), (69.488, 37.988, 0.14))
    m.block(loam, (0, 0, 0.132), (66.5, 34.8, 0.085))
    if near:
        m.block(path, (0, 0, 0.168), (68.831, 3.672, 0.025))
        street_lights(m)
        for j in (-1, 1):
            m.block(stucco[0], (0, 18.963 * j, 0.133), (69.48, 0.069, 0.122))
            m.block(stucco[0], (34.69 * j, 0, 0.133), (0.087, 37.857, 0.122))
    for side in (-1, 1):
        for i in range(5):
            x = (i - 2) * 13.19
            y = side * rng.uniform(8.107, 8.885) if near else side * rng.uniform(7.39, 9.164)
            # Occasional pocket gardens break up the dense street frontage.
            if rng.random() > 0.1:
                bungalow(m, x + rng.uniform(-0.218, 0.221), y, side, near)
            else:
                for j in range(3):
                    roadside_tree(
                        m, x + j * 3.32 - 3.3, y + side * 2.3 * sin(j * 3.76), rng.uniform(6, 9), near
                    )
            if rng.random() < 0.86:
                roadside_tree(
                    m, x - 5.66, side * rng.uniform(5, 15.33), rng.uniform(5.85, 9.35), near, side_yard=True
                )
            if rng.random() < 0.67:
                town_houses.hedge(m, x, side, rng.randrange(3), near)
    return m.model(("Garden lane " if near else "Residential block ") + f"{index:02d}")


# Two-sided street façades and paired stair towers. The window reveals use a
# continuous section from the wall to the recessed pane, without hidden backs.
_rail = finish("Station • bronze railings", "3a474f")
_copper = finish("Station • brass", "bd935b")
_sky = finish("Station • blue glazing", "426780")
_screen = finish("Station • frosted glazing", "92adb5")
_opal = finish("Station • opal glass", "f4e5c6", night=True)
_petals = palette("Station • azaleas", ("d87685", "ffbdd1", "f9eddb"))
for _mat, _rough, _metal in (
    (_rail, 0.34, 0.62),
    (_copper, 0.27, 0.76),
    (_sky, 0.19, 0.31),
    (_screen, 0.32, 0.18),
):
    _socket = _mat.node_tree.nodes.get("Principled BSDF").inputs
    _socket["Roughness"].default_value = _rough
    _socket["Metallic"].default_value = _metal


def _flat_window(m, x, y, z, w, h, side, pane, end=False):
    """Three profiles around an inset sliding light, oriented out of the wall."""
    rings = []
    for inset, offset in ((0, -0.016), (0.025, 0.19), (0.12, 0.185), (0.14, 0.061)):
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            u, v = a * (w / 2 - inset), z + b * (h / 2 - inset)
            if end:
                rings.append((x + side * offset, y + side * u, v))
            else:
                rings.append((x - side * u, y + side * offset, v))
    m.surface(
        _rail,
        rings,
        [(i + j, i + (j + 1) % 4, i + (j + 1) % 4 + 4, i + j + 4) for i in (0, 4, 8) for j in range(4)],
    )
    m.surface(pane, rings[12:], [(0, 1, 2, 3)])
    axis = (side, 0) if end else (0, side)
    town_houses.Wall(m, x, y, *axis).sash_bar(_rail, 0, z, 0.068, h - 0.23, 0.167, 0.059)


def _flat_planting(m, x, y, z, length, depth, detail, end=False):
    """Irregular clumps of azaleas and slender leaves along a planter rim."""
    n = max(3, round(length / (depth * 0.52)))
    for i in range(n):
        centre = ((i + 0.5) / n - 0.5) * length
        offset = detail.uniform(-0.12, 0.12) * depth
        r = detail.uniform(0.38, 0.54) * depth
        h = detail.uniform(0.35, 0.74) * depth
        a, b = (x + offset, y + centre) if end else (x + centre, y + offset)
        crown = [(a, b, z + h)]
        for k in range(5):
            angle = tau * k / 5 + i
            crown.append((a + r * cos(angle), b + r * sin(angle), z + h * 0.39))
        crown.append((a, b, z - h * 0.5))
        faces = [(0, k + 1, (k + 1) % 5 + 1) for k in range(5)]
        faces += [(6, c, b) for _, b, c in faces]
        m.surface(detail.choice(leaf), crown, faces, True)
        # A mass of pointed leaves around each compact core softens the
        # silhouettes at the entrance. Keep the balcony planters lighter.
        count = 32 if end else 9
        for k in range(count):
            angle = 2.4 * k + i
            u, v = cos(angle), sin(angle)
            t = (k + 0.5) / count
            p, q = r * u, r * v
            outer = 1.26 - 0.74 * t * t
            mid = outer * 0.741
            level = z + h * (0.28 + t * 0.81)
            m.surface(
                leaf[(i + 3 * k) % len(leaf)],
                [
                    (a + p * 0.167, b + q * 0.167, z + h * (0.12 + 0.57 * t)),
                    (a + p * mid + q * 0.231, b + q * mid - p * 0.231, level),
                    (a + p * outer, b + q * outer, level + r * (0.016 + 0.257 * sin(angle))),
                    (a + p * mid - q * 0.231, b + q * mid + p * 0.231, level),
                    (a + p * mid, b + q * mid, level + 0.094 * r),
                ],
                [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)],
            )
        for k in range(5):
            angle = 2.4 * k + i
            u, v = cos(angle), sin(angle)
            p, q, t = a + u * r * 0.57, b + v * r * 0.57, z + h * 0.75
            c = (p + 0.49 * u * r, q + 0.49 * v * r, t + r * 0.23)
            m.surface(
                detail.choice(leaf),
                [
                    (a, b, z + h * 0.39),
                    (p + v * r * 0.26, q - u * r * 0.26, t),
                    c,
                    (p - v * r * 0.26, q + u * r * 0.26, t),
                ],
                [(0, 1, 2), (0, 2, 3)],
            )
            if detail.random() < 0.48:
                f = min(0.081, r * 0.35)
                t += 0.33 * f
                m.surface(
                    detail.choice(_petals),
                    [
                        (p + u * f, q + v * f, t + f),
                        (p - v * f, q + u * f, t),
                        (p - u * f, q - v * f, t),
                        (p + v * f, q - u * f, t - 0.7 * f),
                    ],
                    [(0, 1, 2), (0, 2, 3), (0, 3, 1), (1, 3, 2)],
                )


def _flat_balconies(m, x, y, s, w, floors, trim, style, lights, detail):
    """Stone bays, sliding doors and sheltered verandas along the avenue."""
    wall = town_houses.Wall(m, x, y, 0, s)
    count = 4 if w < 23.3 else 5
    pitch = (w - 1.32) / count
    roof = 0.9 + floors * 3.16
    deck = 1.25 if style % 2 else 1.45
    for j in range(count + 1):
        u = x + (j - count / 2) * pitch
        m.block(trim, (u, y + 0.104 * s, roof / 2), (0.354, 0.395, roof))
        m.block(stucco[0], (u, y + 0.306 * s, 2.01), (0.499, 0.259, 3.813))
        m.block(path, (u, y + 0.295 * s, 0.374), (0.624, 0.501, 0.574))
        m.block(trim, (u, y + s * 0.429, 2.852), (0.247, 0.129, 0.87))
        m.block(_opal, (u, y + s * 0.487, 2.86), (0.159, 0.113, 0.664))
        m.block(_copper, (u, y + s * 0.485, 2.572), (0.187, 0.136, 0.054))
    for i, light in enumerate(lights):
        z = i * 3.16 + 0.9
        if i:
            m.block(stucco[0], (x, y + s * (deck / 2 - 0.014), z - 0.113), (w - 0.662, deck + 0.094, 0.239))
            m.block(trim, (x, y + s * deck, z - 0.167), (w - 0.648, 0.117, 0.104))
            m.block(_rail, (x, y + s * (deck - 0.088), z + 1.119), (w - 1.091, 0.09, 0.078))
            for j in range(count + 1):
                u = x + (j - count / 2) * pitch
                wall.inset(_rail, u - x, deck - 0.093, z + 0.53, 0.071, 0.077, 1.157, post=True)
                if j in (0, count) or (style + j) % 2:
                    m.block(trim, (u, y + s * deck * 0.49, z + 1.42), (0.148, deck - 0.25, 2.947))
                else:
                    m.block(stucco[1], (u, y + s * deck * 0.46, z + 0.965), (0.081, deck - 0.32, 1.959))
        for j in range(count):
            u = x + (j - (count - 1) / 2) * pitch
            pane = lit if (light + j * 0.382) % 1 < 0.23 else detail.choice((_sky, _sky, glazing))
            span = pitch - (0.984 if i else 0.714)
            mid = z + (1.22 if i else 1.09)
            _flat_window(m, u, y, mid, span, 2.379 if i else 2.621, s, pane)
            wall.sash_bar(_rail, u - x, mid + 0.594, span - 0.23, 0.064, 0.1645, 0.059)
            if not i:
                m.block(stucco[0], (u, y + s * 0.119, 0.615), (span + 0.25, 0.505, 0.146))
                if (j + style) % 2 == 0:
                    m.block(trim, (u, y + s * 0.695, 0.362), (span - 0.28, 0.714, 0.606))
                    m.block(stucco[0], (u, y + s * 0.695, 0.657), (span - 0.216, 0.793, 0.123))
                    _flat_planting(m, u, y + s * 0.695, 0.709, span - 0.577, 0.638, detail)
                continue
            # Half-bay rail posts and coloured, opaque spandrel panels.
            wall.inset(_rail, u - x, deck - 0.093, z + 0.53, 0.062, 0.077, 1.157, post=True)
            panel = (_screen, stucco[1], trim)[style % 3]
            m.block(panel, (u, y + s * (deck - 0.119), z + 0.513), (pitch - 0.032, 0.065, 0.877))
            if detail.random() < 0.16:
                a = u - 0.24 * pitch
                m.block(trim, (a, y + s * (deck + 0.116), z + 0.884), (1.42, 0.459, 0.36))
                _flat_planting(m, a, y + s * (deck + 0.132), z + 1.047, 1.214, 0.392, detail)
            elif detail.random() < 0.26:
                # Slatted condenser boxes beside a selection of sliding doors.
                a = u + 0.303 * pitch
                m.block(stucco[1], (a, y + s * 0.237, z + 2.676), (0.886, 0.526, 0.455))
                for k in range(3):
                    m.block(_rail, (a, y + s * 0.499, z + 2.56 + k * 0.091), (0.652, 0.06, 0.043))
    m.block(stucco[0], (x, y + deck * s / 2, roof - 0.075), (w - 0.624, deck + 0.248, 0.253))
    m.block(trim, (x, y + (deck + 0.109) * s, roof + 0.062), (w - 0.59, 0.158, 0.113))


def _flat_portal(m, x, s, d, floors, trim, lights, detail):
    """Stair lights, stone surrounds, recessed entry doors and a supported canopy."""
    roof = 0.9 + floors * 3.16
    bay = (d - 5.16) / 4
    m.block(trim, (x + s * 0.244, 0, roof * 0.5), (0.782, 4.337, roof))
    m.block(stucco[0], (x + s * 0.546, 0, roof + 0.111), (0.548, 4.761, 0.354))
    for i, light in enumerate(lights):
        z = i * 3.16 + 0.9
        if i:
            _flat_window(m, x + s * 0.635, 0, z + 1.43, 2.584, 2.845, s, lit if light < 0.6 else _sky, True)
            m.block(_rail, (x + s * 0.759, 0, z + 1.09), (0.118, 2.41, 0.081))
        for t in (-1, 1):
            for j in range(2):
                v = t * (2.58 + (j + 0.5) * bay)
                pane = lit if (light + 0.29 * j + t * 0.17) % 1 < 0.24 else _sky
                _flat_window(m, x, v, z + 1.57, bay - 0.728, 1.86, s, pane, True)
                m.block(stucco[0], (x + s * 0.133, v, z + 0.59), (0.392, bay - 0.467, 0.136))
            m.block(
                stucco[0], (x + s * 0.074, t * (1.048 + d / 4), z - 0.279), (0.28, d / 2 - 2.095, 0.171)
            )
    m.block(path, (x + s * 1.207, 0, 0.172), (2.548, 5.466, 0.168))
    _flat_window(m, x + s * 0.635, 0, 1.802, 3.144, 3.195, s, lit, True)
    m.block(_rail, (x + s * 0.756, 0, 2.763), (0.111, 2.965, 0.074))
    m.block(_rail, (x + s * 1.198, 0, 3.653), (2.661, 5.759, 0.274))
    m.block(_copper, (x + s * 1.193, 0, 3.691), (2.787, 5.866, 0.083))
    # The call panel sits below the right-hand lantern.
    m.block(_rail, (x + s * 0.951, s * 1.89, 1.379), (0.077, 0.267, 0.371))
    m.block(_copper, (x + s * 0.99, s * 1.89, 1.379), (0.032, 0.235, 0.341))
    for j in range(3):
        m.block(_rail, (x + s * 1.005, s * 1.89, 1.442 + j * 0.029), (0.014, 0.148, 0.011))
        for k in range(3):
            m.block(
                _rail, (x + s * 1.007, s * 1.89 + 0.056 * (k - 1), 1.257 + 0.049 * j), (0.02, 0.035, 0.032)
            )
    for j in range(7):
        m.block(trim, (x + s * 1.552, (j - 3) * 0.696, 3.517), (1.766, 0.085, 0.067))
    for t in (-1, 1):
        # A narrow downpipe in the reveal between stair and living room bays.
        pipe_x, pipe_y = x + s * 0.267, t * 2.397
        m.tube(_rail, [(pipe_x, pipe_y, 0.11), (pipe_x, pipe_y, roof)], [0.074, 0.074], 6)
        for i in range(1, floors, 2):
            m.block(trim, (x + s * 0.167, pipe_y, i * 3.16 + 0.623), (0.381, 0.164, 0.087))
        m.block(_rail, (x + s * 0.751, t * 1.021, 1.501), (0.101, 0.062, 2.514))
        m.block(_rail, (x + s * 0.72, t * 0.506, 0.425), (0.089, 0.971, 0.197))
        m.block(_copper, (x + s * 0.825, t * 0.153, 1.464), (0.091, 0.056, 0.79))
        for z in (1.101, 1.826):
            m.block(_copper, (x + s * 0.738, t * 0.153, z), (0.139, 0.042, 0.041))
        m.block(_opal, (x + s * 1.762, t * 1.036, 3.495), (0.529, 0.332, 0.068))
        m.block(stucco[0], (x + s * 0.626, t * 1.89, 1.838), (0.641, 0.544, 3.437))
        m.block(_rail, (x + s * 0.968, t * 1.89, 2.154), (0.167, 0.269, 0.778))
        m.block(_opal, (x + s * 1.053, t * 1.89, 2.147), (0.115, 0.192, 0.57))
        m.block(_rail, (x + s * 2.187, t * 2.43, 1.859), (0.164, 0.165, 3.4))
        m.block(_copper, (x + s * 2.187, t * 2.43, 0.542), (0.202, 0.203, 0.612))
        m.block(trim, (x + s * 1.085, t * (2.641 + bay), 0.441), (0.978, bay * 1.563, 0.718))
        m.block(stucco[0], (x + s * 1.085, t * (2.641 + bay), 0.783), (1.052, bay * 1.58, 0.141))
        _flat_planting(m, x + s * 1.085, t * (2.641 + bay), 0.839, bay * 1.415, 0.868, detail, True)


def _flat_roof(m, x, w, d, z, trim):
    """Capped parapets, lift overrun, duct headers and rooftop fan grilles."""
    m.block(stucco[0], (x, 0, z + 0.054), (w + 0.86, d + 0.65, 0.274))
    m.block(path, (x, 0, z + 0.183), (w - 0.13, d - 0.12, 0.117))
    for s in (-1, 1):
        m.block(trim, (x, s * d / 2, z + 0.381), (w + 0.19, 0.242, 0.447))
        m.block(trim, (x + s * w / 2, 0, z + 0.383), (0.247, d + 0.171, 0.45))
        m.block(stucco[0], (x, s * d / 2, z + 0.623), (w + 0.28, 0.309, 0.104))
        m.block(stucco[0], (x + s * w / 2, 0, z + 0.621), (0.314, d - 0.28, 0.107))
    a = x + w * 0.18
    m.block(stucco[1], (a, 0, z + 1.797), (w * 0.34, d * 0.46, 3.2))
    m.block(trim, (a, 0, z + 3.413), (w * 0.36, d * 0.49, 0.227))
    m.block(_rail, (a - w * 0.17, -2.278, z + 1.382), (0.203, 1.208, 2.344))
    for s in (-1, 1):
        for j in range(5):
            m.block(_rail, (a, s * d * 0.23, z + 1.999 + 0.192 * j), (w * 0.229, 0.254, 0.109))
    m.block(_rail, (x - 1.943, 0, z + 0.568), (4.69, 0.883, 0.703))
    for v in (-3, 0, 3):
        m.block(trim, (x - 5, v, z + 0.379), (2.711, 2.669, 0.337))
        m.block(stucco[1], (x - 5, v, z + 1.094), (2.528, 2.391, 1.185))
        m.tube(_rail, [(x - 5, v, z + 1.64), (x - 5, v, z + 1.723)], [0.961, 0.961], 12)
        for k in range(-3, 4):
            m.block(path, (x - 5, v + k * 0.217, z + 1.739), (1.809 - k * k * 0.05, 0.082, 0.068))


def apartment_block(index):
    m = Exterior()
    m.block(path, (0, 0, 0.02), (69.488, 37.988, 0.18))
    detail = Random(5923 + index)
    for building, x in enumerate((-16.8, 16.8)):
        h = rng.randrange(5, 12)
        high = 3.16 * h + 0.9
        w = rng.uniform(20.4, 27.0)
        d = rng.uniform(15.9, 21.4)
        facade = rng.choice(stucco)
        # Preserve the neighbourhood sequence, one light draw per floor and side.
        lights = [(rng.random(), rng.random()) for _ in range(h)]
        style = 2 * index + building
        trim = (tile[6], tile[1], tile[7], stucco[5], tile[2])[style % 5]
        m.block(facade, (x, 0, high / 2), (w, d, high - 0.042))
        m.block(trim, (x, 0, 0.279), (w + 0.17, d + 0.17, 0.458))
        for s, bank in zip((-1, 1), zip(*lights)):
            _flat_balconies(m, x, s * d / 2, s, w, h, trim, style, bank, detail)
            _flat_portal(m, x + s * w / 2, s, d, h, trim, bank, detail)
        _flat_roof(m, x, w, d, high, trim)
        for j in range(3):
            roadside_tree(m, x + j * 8 - 8, 14.44, rng.uniform(6, 9))
    return m.model(f"Station quarter {index:02d}")


def park_block(index):
    m = Mesh()
    m.block(loam, (0, 0, 0.02), (69.488, 37.988, 0.09))
    m.block(path, (0, 0, 0.067), (2.28, 37.961, 0.05))
    for _ in range(36):
        side = rng.choice((-1, 1))
        roadside_tree(m, side * rng.uniform(3.0, 31.0), rng.uniform(-15.0, 15.0), rng.uniform(7, 13.0))
    return m.model(f"Pocket woodland {index:02d}")


def street_lights(m):
    for x, y in [(-31.926, -18.48), (31.926, 18.48)]:
        side = 1 if y > 0 else -1
        m.turn(gutters, x, y, [(0.119, 0.164), (0.389, 0.164), (0.511, 0.095), (4.87, 0.071)], 8)
        m.tube(
            gutters,
            [(x, y, 4.817), (x, y + 0.533 * side, 5.399), (x, y + 1.368 * side, 5.52)],
            [0.072, 0.064, 0.061],
            6,
        )
        m.block(gutters, (x, y + 1.352 * side, 5.532), (0.362, 0.827, 0.133))
        m.block(lit, (x, y + 1.352 * side, 5.444), (0.31, 0.69, 0.056))


# One continuous set of coordinates for each street avoids gaps and offsets
# between adjoining intersections. Only city blocks receive a road base.
house_models = [residence_block(i) for i in range(15)]
close_models = [residence_block(i, True) for i in range(11)]
apt_models = [apartment_block(i) for i in range(5)]
park_models = [park_block(i) for i in range(4)]
streetworks = Mesh()
streets = collection("Neighbourhood roads   /   junctions and crossings", scenery)
district = collection("Avenue ends   /   public space", scenery)
widths = [0, 80, 148, 232, 307, 386, 453]


def x_edge(i):
    k = abs(i - 0.5) - 3.5
    if k < 0:
        return (i - 0.5) * 508 / 7
    return (254 + widths[int(k)]) * (1 if i > 0 else -1)


def y_edge(j):
    if j < -7:
        return -173.5 + (j + 7) * 45.2 + 4 * sin(j * 2.48)
    if j > 7:
        return 434.5 + (j - 7) * 44 + 4 * sin(j * 3.869)
    return (-173.5, -134.54, -93.1, -54, -13.86, 32.14, 74, 119, 159, 201, 246, 298, 341, 391, 434.5)[j + 7]


def roads(i, j, x0, x1, y0, y1):
    # The arterial meets the ends of the academy road, which is 15.72 m wide.
    w, d = x1 - x0, y1 - y0
    streetworks.block(town.road, ((x0 + x1) / 2, (y0 + y1) / 2, -0.012), (w, d, 0.078))
    if j not in (-7, 7) or abs(i) > 3:
        for t in range(1, 10):
            x = x0 + t * w / 10
            streetworks.block(stripe, (x, y0, 0.031), (3.291, 0.114, 0.006))
    if i not in (-3, 4) or not -7 <= j < 7:
        for t in range(2, 7):
            streetworks.block(stripe, (x0, y0 + t * d / 8, 0.031), (0.108, 2.508, 0.006))
    if j == -3:
        for s in (-1, 1):
            streetworks.block(stripe, ((x1 + x0) / 2, y0 + s * 7.519, 0.034), (w - 10.407, 0.149, 0.006))
        if abs(i) <= 6:
            town.item(streets, town.crosswalk, x0 + 7.021, y0, 0, 0, 14.7)
    if j not in (-7, 7, -3) and (abs(i) == 4 or abs(i) == 5 and j in (-4, -2)):
        town.item(streets, town.crosswalk, x0 + 6.277, y0, 0, 0, 6.493)
    if j in (-4, -3) and i not in (-3, 4):
        town.item(streets, town.crosswalk, x0, y0 + 12.191 if j == -3 else y1 - 11.799, 0, pi / 2, 6.224)


for i in range(-9, 10):
    for j in range(-14, 14):
        if -3 <= i <= 3 and -7 <= j < 7:
            continue
        x0, x1 = x_edge(i), x_edge(i + 1)
        y0, y1 = y_edge(j), y_edge(j + 1)
        radius = hypot((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 131.5)
        if radius > 714:
            continue
        roads(i, j, x0, x1, y0, y1)
        if (i, j) in ((4, -3), (4, -4), (-4, -4)):
            continue
        left = 0 if i == 4 and -7 <= j < 7 else 3.5
        right = 0 if i == -4 and -7 <= j < 7 else 3.5
        low = 0 if abs(i) <= 3 and j == 7 else (7.86 if j == -3 else 3.5)
        high = 0 if abs(i) <= 3 and j == -8 else (7.86 if j == -4 else 3.5)
        x, y = (x0 + left + x1 - right) / 2, (y0 + low + y1 - high) / 2
        sx, sy = (x1 - right - x0 - left) / 69.5, (y1 - high - y0 - low) / 38
        near = abs(i) <= 4 and -8 <= j <= 7
        n = rng.random()
        if abs(i) in (5, 6) and j in (-4, -3) or (radius > 441 and n < 0.092):
            model = rng.choice(apt_models)
        elif radius > 668 or (not near and n < 0.199):
            model = rng.choice(park_models)
        else:
            model = rng.choice(close_models if near else house_models)
        angle = rng.choice((0.0, pi))
        group = homes if model in house_models + close_models else blocks
        site = place(model.name, model, group, (x, y, 0), angle)
        site.scale = (sx, sy, rng.uniform(0.973, 1.055) if near else rng.uniform(0.894, 1.127))
streetworks.install("Asphalt and lane markings", streets)
town.draw(district)
DISTRICT_VIEWS = town.DISTRICT_VIEWS
DISTRICT_REFS = town.DISTRICT_REFS


def contour(index, radius, base, amplitude, color, shade):
    """Non-intersecting concentric relief bands viewed through successively bluer air."""
    m = Mesh()
    mat = finish(f"Ridge {index}", color, grain=shade)
    samples = 490
    steps = 10
    vertices = []
    cells = []
    phases = [rng.uniform(0, tau) for _ in range(6)]
    for i in range(samples):
        a = tau * i / samples
        for j in range(steps):
            v = j / (steps - 1)
            b = a + 0.022 * v
            height = base + amplitude * sum(
                k * sin(f * b + p)
                for k, f, p in zip(
                    (0.41, 0.3, 0.22, 0.14, 0.078, 0.039), (7, 13, 20, 38, 83, 139), phases, strict=True
                )
            )
            r = radius + v * 114 + 10 * sin(19 * a + index) + rng.uniform(-1.5, 1.5)
            z = (height + rng.uniform(-2, 2)) * sin(pi * v) ** 1.2 - 3.0
            vertices.append((r * cos(a), 131.5 + r * sin(a), z))
            if j < steps - 1:
                p = i * steps + j
                q = ((i + 1) % samples) * steps + j
                cells.append((p, p + 1, q + 1, q))
    m.surface(mat, vertices, cells, True)
    m.install(f"Mountain silhouette • {index}", hills)


contour(1, 762, 44, 36, "446e61", "84a770")
contour(2, 902, 64, 51, "4b798b", "78a49b")
contour(3, 1044, 92, 62, "6396b4", "9ec2d8")
# Fixed study cameras shared by the Blender gallery and the walk exporter.
STREET_VIEWS = [
    ("gardenrow", "Houses opposite West Park", (-269.4, -13.4, 1.75), (-289.3, -0.6, 2.4), 36, 0.108),
    (
        "brickgate",
        "The gate lantern and letter box",
        (273.4, 32.33, 1.632),
        (277.07, 39.76, 1.922),
        30,
        0.024,
    ),
    ("street", "The southern street", (-84.9, -164.06, 1.78), (-67.5, -180.417, 3.417), 32, 0.061),
    ("sunroom", "A corner bay and balcony", (11, -170.92, 1.78), (0, -180, 2.2), 29, 0.102),
    ("laundry", "Kitchen gardens and service lane", (253.2, 52.18, 1.75), (270, 53.3, 2.08), 33, 0.063),
    ("northbank", "Rooflines beyond the track", (-30, 435.9, 16.1), (-3, 447, 4.8), 33, 0.02),
    ("rye", "The outer district", (364.6, 28.0, 1.722), (385.71, 41.541, 3.482), 34, 0.08),
    ("crossing", "Station quarter", (327.66, -17.4, 1.78), (354, -33.25, 4.3), 25, 0.115),
    ("stack", "The brass entrance canopy", (335.1, -28.94, 1.626), (342.34, -36.6, 2.26), 29, 0.035),
    ("flats", "Upper balconies", (-338.4, -51.98, 10.955), (-354.6, -38.9, 10.74), 45, 0.01),
    ("shopcorner", "Corner bakehouse", (253.954, 9.001, 2.642), (261.131, 15.291, 3.214), 24, 0.021),
    ("fanlight", "Fanlights on the café terrace", (259.5, -27.41, 1.613), (265.28, -31.7, 1.88), 30, 0.034),
    ("station", "Avenue façades", (249, -4, 2.4), (271, -34, 6.9), 29, 0.021),
    ("bandstand", "The park gazebo", (-297.881, -36.61, 1.721), (-301.55, -44.661, 2.161), 24, 0.053),
    ("linden", "Under the maples", (256.6, 30.1, 1.85), (274.2, 40.4, 2.2), 31, 0.097),
]
