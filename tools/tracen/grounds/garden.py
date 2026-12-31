"""Tracen grounds. All dimensions in metres, +Y through the gate.

Run in Blender. The tree() entry point also places trees elsewhere on the lawn.
The same seed always produces the same crown, rotation and dimensions.
"""

from itertools import pairwise
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector

data = bpy.data
UP = Vector((0, 0, 1))


def collection(name, parent=None):
    sub = data.collections.new(name)
    (parent or bpy.context.scene.collection).children.link(sub)
    return sub


garden = collection('Main gate & approach')
entry = collection('Gate • brickwork, plaque and light', garden)
rail = collection('Gate • rolling ironwork', garden)
walk = collection('Avenue • stonework and fixtures', garden)
plants = collection('Avenue • trees and planting', garden)
court = collection('Fountain lawns • shade trees', garden)
grove = collection('Campus • park trees', garden)


def rgb(h):
    return tuple(((int(h[i : i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 for i in (0, 2, 4)) + (1.0,)


def finish(
    name,
    color,
    rough=0.58,
    metal=0.0,
    *,
    shade='',
    scale=4.0,
    relief=0.0,
    vertical=1.0,
    leaf=False,
    night=0.0,
):
    mat = data.materials.new('Avenue • ' + name)
    mat.diffuse_color = rgb(color)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    connect = mat.node_tree.links.new
    core = nodes.get('Principled BSDF')
    core.location = (50, 80)
    out = nodes.get('Material Output')
    out.location = (620, 80)
    inputs = core.inputs
    inputs['Base Color'].default_value = rgb(color)
    inputs['Roughness'].default_value = rough
    inputs['Metallic'].default_value = metal
    if shade:
        xyz = nodes.new('ShaderNodeTexCoord')
        xyz.location = (-1080, 90)
        coords = xyz.outputs['Object']
        if vertical != 1:
            stretch = nodes.new('ShaderNodeVectorMath')
            stretch.location = (-880, 90)
            stretch.operation = 'MULTIPLY'
            stretch.inputs[1].default_value = (1, 1, vertical)
            connect(coords, stretch.inputs[0])
            coords = stretch.outputs[0]
        noise = nodes.new('ShaderNodeTexNoise')
        noise.location = (-660, 90)
        noise.inputs['Scale'].default_value = scale
        noise.inputs['Detail'].default_value = 5
        noise.inputs['Roughness'].default_value = 0.67
        connect(coords, noise.inputs['Vector'])
        ramp = nodes.new('ShaderNodeValToRGB')
        ramp.location = (-370, 100)
        a, b = ramp.color_ramp.elements
        a.position, a.color = 0.21, rgb(shade)
        b.position, b.color = 0.74, rgb(color)
        connect(noise.outputs['Fac'], ramp.inputs[0])
        connect(ramp.outputs[0], inputs['Base Color'])
        if relief:
            bump = nodes.new('ShaderNodeBump')
            bump.location = (-300, -190)
            bump.inputs['Strength'].default_value = 0.45
            bump.inputs['Distance'].default_value = relief
            connect(noise.outputs['Fac'], bump.inputs['Height'])
            connect(bump.outputs['Normal'], inputs['Normal'])
    if leaf:
        inputs['Specular IOR Level'].default_value = 0.19
        # Soft blue-green skylight on the undersides of the lower branches.
        inputs['Emission Color'].default_value = rgb('43885a')
        inputs['Emission Strength'].default_value = 0.105
        back = nodes.new('ShaderNodeBsdfTranslucent')
        back.location = (30, 300)
        back.inputs['Color'].default_value = rgb(color)
        mix = nodes.new('ShaderNodeMixShader')
        mix.location = (390, 170)
        mix.inputs[0].default_value = 0.28
        connect(core.outputs[0], mix.inputs[1])
        connect(back.outputs[0], mix.inputs[2])
        connect(mix.outputs[0], out.inputs[0])
    if night:
        inputs['Emission Color'].default_value = rgb('ffdd92')
        inputs['Emission Strength'].default_value = 0.10
        mat['night'] = night
    return mat


def place(name, model, group, pos=(0, 0, 0), angle=0.0, bevel=0.0):
    obj = data.objects.new(name, model)
    group.objects.link(obj)
    obj.location = pos
    obj.rotation_euler.z = angle
    if bevel:
        edge = obj.modifiers.new('Rounded arrises', 'BEVEL')
        edge.width = bevel
        edge.segments = 2
        edge.harden_normals = True
        normals = obj.modifiers.new('Planar highlights', 'WEIGHTED_NORMAL')
        normals.keep_sharp = True
    return obj


class Mesh:
    """One editable mesh per assembly, with named finishes."""

    def __init__(self):
        self.v = []
        self.f = []
        self.mats = {}
        self.indices = []
        self.smooth = []

    def surface(self, mat, points, faces, smooth=False):
        start = len(self.v)
        self.v.extend(points)
        self.f.extend(tuple(start + i for i in face) for face in faces)
        n = len(self.f) - len(self.indices)
        self.indices.extend([self.mats.setdefault(mat, len(self.mats))] * n)
        self.smooth.extend([smooth] * n)

    def model(self, name):
        model = data.meshes.new(name)
        model.from_pydata(self.v, [], self.f)
        for mat in self.mats:
            model.materials.append(mat)
        model.polygons.foreach_set('material_index', self.indices)
        model.polygons.foreach_set('use_smooth', self.smooth)
        model.update()
        return model

    def install(self, name, group, **kwargs):
        return place(name, self.model(name), group, **kwargs)

    def block(self, mat, center, size, angle=0.0):
        x, y, z = center
        a, b, h = (w / 2 for w in size)
        u, v = cos(angle), sin(angle)
        self.surface(
            mat,
            [
                (x + i * u - j * v, y + i * v + j * u, z + k)
                for k in (-h, h)
                for i, j in ((-a, -b), (a, -b), (a, b), (-a, b))
            ],
            [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)],
        )

    def tube(self, mat, points, radii, sides=8, uneven=0.0, smooth=True, phase=0.0):
        """Transport the profile along a stem or rail without twisting at a bend."""
        ps = [Vector(p) for p in points]
        rings = []
        u = None
        for i, (p, r) in enumerate(zip(ps, radii, strict=True)):
            t = (ps[min(i + 1, len(ps) - 1)] - ps[max(i - 1, 0)]).normalized()
            if u is None:
                u = Vector((1, 0, 0)) if abs(t.x) < 0.85 else Vector((0, 1, 0))
            v = t.cross(u).normalized()
            u = v.cross(t)
            for j in range(sides):
                a = tau * j / sides + phase
                scale = 1 + uneven * (sin(5 * a + 0.17 * i) + 0.42 * cos(3 * a))
                rings.append(p + r * scale * (cos(a) * u + sin(a) * v))
        end = len(rings) - sides
        faces = [
            (k + j, k + (j + 1) % sides, k + (j + 1) % sides + sides, k + j + sides)
            for k in range(0, end, sides)
            for j in range(sides)
        ]
        self.surface(mat, rings, faces, smooth)
        self.f.extend(
            [
                tuple(range(len(self.v) - len(rings) + sides - 1, len(self.v) - len(rings) - 1, -1)),
                tuple(range(len(self.v) - sides, len(self.v))),
            ]
        )
        self.indices.extend([self.mats[mat]] * 2)
        self.smooth.extend([False] * 2)

    def turn(self, mat, x, y, profile, n=20, **opts):
        self.tube(mat, [(x, y, h) for h, r in profile], [r for h, r in profile], n, **opts)


def radial(a, r=1.0, z=0.0):
    return Vector((r * cos(a), r * sin(a), z))


bark = finish(
    'Zelkova • fissured bark', 'a88f6d', 0.86, shade='3f362b', scale=24.0, relief=0.037, vertical=0.24
)
greens = [
    finish('Zelkova • ' + n, c, 0.62, leaf=True)
    for n, c in (
        ('inner leaf', '285f45'),
        ('forest', '327c47'),
        ('heart', '4e9949'),
        ('midsummer', '66ab4d'),
        ('fresh', '8bc054'),
        ('sunlit', 'a2d066'),
        ('new tips', 'afdb74'),
    )
]
stock = {}


def blade(model, mat, base, a, length, rise, twist, detailed):
    """A tapered folded leaf. The ridge runs along the midrib."""
    axis = radial(a, length, length * rise)
    w = radial(a + pi / 2, length * 0.265, twist * length)
    mid = base + axis * 0.46
    end = base + axis
    if detailed:
        tip = mid + UP * (0.085 * length)
        model.surface(mat, [base, mid - w, end, mid + w, tip], [(0, 1, 4), (4, 1, 2), (0, 4, 3), (4, 2, 3)])
    else:
        model.surface(mat, [base, mid - w, end, mid + w], [(0, 1, 2, 3)])


def tree_model(seed, detailed):
    """Spreading, open, vase-shaped zelkova with leafed sprays on an axial skeleton."""
    rng = Random(seed)
    u = rng.uniform
    model = Mesh()

    def wood(pts, radii, sides, fluting=0.05):
        model.tube(bark, pts, radii, sides if detailed else max(4, sides // 2), fluting)

    phase = u(0, tau)
    for i in range(9):
        a = phase + tau * i / 9
        wood(
            [
                radial(a, 0.17, u(0.27, 0.68)),
                radial(a, 0.32, 0.16),
                radial(a, 0.52, 0.035),
                radial(a + u(-0.3, 0.3), u(0.73, 1.1), -0.045),
            ],
            [0.16, 0.134, 0.088, 0.014],
            10,
            0.11,
        )
    trunk = [Vector((0, 0, -0.08)), Vector((0, 0, 0.14))]
    for h in (0.53, 1.47, 2.42, 3.12, 3.86, 4.68, 5.63, 6.64, 7.5, 8.62):
        trunk.append(radial(phase + 0.3 * h, 0.03 * h + u(-0.05, 0.05), h))
    wood(trunk, [0.48, 0.418, 0.36, 0.322, 0.303, 0.265, 0.235, 0.213, 0.175, 0.14, 0.078, 0.03], 18, 0.084)

    def spray(p, a, hue):
        for s in range(5 if detailed else 3):
            b = a + s * 2.4
            direction = radial(b, u(0.31, 0.69), u(-0.38, 0.59))
            if detailed:
                wood([p, p + direction], [0.014, 0.004], 4)
            # Opposed leaves with a golden-angle rotation at the next node.
            tone = hue + u(-0.9, 0.9)
            num = 24 if detailed else 13
            for i in range(num):
                t = (i + 1) / num
                pos = p + t * direction
                outer = b + (1 if i % 2 else -1) * u(0.19, 1.8)
                col = greens[min(6, max(0, round(tone + u(-1, 1) + t * 0.6)))]
                blade(
                    model,
                    col,
                    pos,
                    outer,
                    u(0.165, 0.332) if detailed else u(0.32, 0.58),
                    u(-0.8, 0.7),
                    u(-0.18, 0.18),
                    detailed,
                )

    for k in range(12):
        angle = phase + 2.4 * k + u(-0.13, 0.13)
        start = trunk[4 + k // 2].lerp(trunk[5 + k // 2], u(0.12, 0.4) + 0.5 * (k % 2))
        r = (2.57 - 0.13 * k if k < 10 else 0.43) * u(0.85, 1.2)
        end = radial(angle, r, 4.91 + 0.31 * k + u(-0.26, 0.26))
        elbow = start.lerp(end, 0.45) + radial(angle + 0.65, u(-0.15, 0.36), -0.1)
        radius = 0.181 - k * 0.009
        wood(
            [
                start,
                start.lerp(elbow, 0.37) + radial(angle, 0.06),
                elbow,
                elbow.lerp(end, 0.49) + radial(angle + 1.57, u(-0.17, 0.17)),
                end,
            ],
            [radius, radius * 0.92, radius * 0.79, radius * 0.62, 0.061],
            12,
        )
        for j in range(5):
            stem = elbow.lerp(end, (0.1, 0.36, 0.65, 0.86, 1)[j])
            az = angle + (-1 if j % 2 else 1) * u(0.29, 1.2)
            axis = radial(az, u(1.16, 1.87), u(0.46, 1.28))
            knee = stem + axis * 0.55 + radial(az + pi / 2, u(-0.25, 0.25), -0.08)
            joint = stem + axis
            wood([stem, knee, joint], [0.077, 0.048, 0.028], 7)
            tint = (joint.z - 3.8) * 0.5 + u(0.05, 1.3)
            for l in range(4):
                node = knee.lerp(joint, 0.46 * l if l < 3 else 1.0)
                a = az + l * 2.4 + u(-0.32, 0.32)
                tip = node + radial(a, u(0.45, 0.92), u(-0.22, 0.7))
                wood([node, tip], [0.032, 0.014], 5)
                spray(tip, a, tint)
    mesh = model.model('Zelkova • ' + ('crown' if detailed else 'grove') + f' {seed:02d}')
    return mesh, max(v[2] for v in model.v)


def tree(x, y, height, seed, hero=False, group=None):
    """Instance a park tree. Hero crowns have individual folded leaves and twigs."""
    variant = (143 + seed % (4 if hero else 3), hero)
    if variant not in stock:
        stock[variant] = tree_model(*variant)
    model, h = stock[variant]
    rng = Random(seed)
    plant = place(f'Zelkova • {seed:02d}', model, group or grove, (x, y, 0), rng.uniform(0, tau))
    scale = height / h
    plant.scale = (scale * rng.uniform(0.91, 1.06), scale * rng.uniform(0.94, 1.04), scale)
    return plant


for side in (-1, 1):
    for i, y in enumerate((6.5, 15.5, 24.5, 33.5, 42.5, 51.5)):
        tree(side * 7.31, y, (11.9, 11.7, 11.3, 12.2, 11.9, 11.5)[i], i + 10 * side, True, plants)
    tree(side * 11.7, 95.0, 11.0, 55 + side, True, court)
    tree(side * 11.0, 74.0, 8.0, 80 + side, True, court)

# The masonry is individual running-bond geometry with a recessed mortar core.
clay = [
    finish(f'Gate • brick {i:02d}', c, 0.81, shade='853b2c', scale=25, relief=0.006)
    for i, c in enumerate(('d77a52', 'd26f48', 'd56c45', 'db8a59', 'd68c56', 'cb6a49', 'cd7e56'))
]
mortar = finish('Lime mortar', 'c9ad8e', 0.92, shade='a98969', scale=17, relief=0.006)
granite = finish('Grey plinth', 'bec2b6', 0.84, shade='959a8e', scale=7, relief=0.005)
marble = finish('Pale coping', 'f4f3e6', 0.59, shade='d5d5c7', scale=5, relief=0.004)
iron = finish('Gunmetal', '374655', 0.32, 0.58, shade='1c222c', scale=6, relief=0.001)
enamel = finish('Plaque • midnight enamel', '20354b', 0.26, 0.31)
gold = finish('Satin gilt', 'f5c767', 0.31, 0.66, shade='d0993f', scale=87, relief=0.0004)
glass = finish('Lantern • warm glass', 'fff8de', 0.22, night=5.5)
silver = finish('Brushed steel', '919ba0', 0.32, 0.75)
base_limestone = finish('Walkway • lime', 'e1ded2', 0.81, shade='c7c6b9', scale=8, relief=0.0036)


def span(a, b):
    return ((a + b) / 2, b - a)


def wall_run(a, b, name):
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = (dx * dx + dy * dy) ** 0.5
    angle = Vector((dx, dy)).to_3d().to_track_quat('X', 'Z').to_euler().z
    # Terminate the wing inside each 720 mm pier. The acute corner at
    # the splayed return needs a longer setback to clear the coping.
    courses = round(length / 0.86)
    n = round(length / 0.26)
    start = 0.224 if name == 'Wing wall' else 0
    length -= start + (0.111 if name == 'Wing wall' else 0)
    core, units = Mesh(), Mesh()
    core.block(mortar, (length / 2, 0, 1.20), (length, 0.441, 1.916))
    # A 1 mm plinth step and a 1 mm wider mortar joint separate the
    # horizontal courses where the walls bed into the piers.
    core.block(granite, (length / 2, 0, 0.11), (length - 0.008, 0.54, 0.262))
    core.block(marble, (length / 2, 0, 2.23), (length, 0.56, 0.14))
    # Individual weathered limestone covers. A narrow joint exposes the
    # continuous bed below, so the projecting drip cannot trap a ray.
    for i in range(courses):
        x = (i + 0.5) * length / courses
        w = length / courses - 0.009
        core.block(marble, (x, 0, 2.314), (w, 0.586, 0.046))
        for side in (-1, 1):
            core.block(granite, (x, side * 0.269, 2.146), (w - 0.003, 0.029, 0.043))
    rng = Random(name)
    for row in range(16):
        coords = [0] + [(i + 0.5 * (row % 2)) * length / n for i in range(1 - row % 2, n)] + [length]
        for x0, x1 in pairwise(coords):
            x, w = span(x0, x1)
            units.block(
                rng.choice(clay), (x, 0, 0.3 + row * 0.12), (w - 0.009, rng.uniform(0.458, 0.464), 0.11)
            )
    for mesh, label, r in ((core, 'cap', 0.009), (units, 'brick', 0.003)):
        mesh.v = [(x + start, y, z) for x, y, z in mesh.v]
        obj = mesh.install(name + ' • ' + label, entry, pos=(a[0], a[1], 0), angle=angle, bevel=r)
        if mesh is units:
            # The 3 mm brick arris only needs one strip to hold its highlight.
            obj.modifiers[0].segments = 1


def pier(x, y, main=False):
    profile = Mesh()
    bond = Mesh()
    width = 1.04 if main else 0.72
    rows = 20 if main else 17
    top = 0.24 + rows * 0.12
    rng = Random(x)
    profile.block(granite, (0, 0, 0.112), (width + 0.107, width + 0.107, 0.256))
    profile.block(mortar, (0, 0, (top + 0.24) / 2), (width - 0.018, width - 0.018, top - 0.24))
    n = round(width / 0.26)
    for row in range(rows):
        for i in range(n):
            for j in (-1, 1):
                p = (i - (n - 1) * 0.5) * width / n
                z = 0.30 + 0.12 * row
                # Alternate the direction of the headers at all four corners.
                wide = width / n - 0.009
                depth = width / n * 0.5 - 0.006
                pos = (width - depth) * 0.5
                for u, v, a, b in (
                    (p, j * pos, wide, depth),
                    (j * pos, p * (1 - 1 / n), depth, wide * (1 - 1 / n)),
                ):
                    if row % 2:
                        u, v, a, b = v, u, b, a
                    bond.block(rng.choice(clay), (u, v, z), (a, b, 0.111))
    # A single square sweep keeps the drip, bed mould and sloping cap
    # continuous around the corners without stacking hidden stone faces.
    section = (
        [(0, 1.115), (0.017, 1.14), (0.045, 1.14), (0.071, 1.09),
         (0.212, 1.09), (0.242, 1.127), (0.257, 1.175), (0.279, 1.175),
         (0.301, 1.222), (0.309, 1.222), (0.309, 1.27), (0.383, 1.27),
         (0.396, 1.244), (0.412, 1.046), (0.451, 1.046), (0.467, 1.01),
         (0.514, 0.872), (0.54, 0.85)]
        if main
        else [(0, 0.746), (0.023, 0.774), (0.037, 0.774), (0.045, 0.749), (0.058, 0.749),
              (0.068, 0.819), (0.11, 0.819), (0.124, 0.802), (0.163, 0.727)]
    )
    profile.turn(marble, 0, 0, [(top + z, w * cos(pi / 4)) for z, w in section], 4, phase=pi / 4, smooth=False)
    top += section[-1][0]
    label = 'Gatepost' if main else 'Return pier'
    profile.install(label + ' • limestone', entry, pos=(x, y, 0), bevel=0.004)
    fired = bond.install(label + ' • fired clay', entry, pos=(x, y, 0), bevel=0.0035)
    fired.modifiers[0].segments = 1
    return top


def inscription():
    """Turn a local Mincho font into raised meshes. No font file in the scene."""
    font_dir = Path('/System/Library/Fonts')
    paths = list(font_dir.glob('*明朝*')) + [
        Path('/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc'),
        Path('C:/Windows/Fonts/msmincho.ttc'),
    ]
    font_path = next((p for p in paths if p.is_file()), None)
    if not font_path:
        raise FileNotFoundError('A Japanese Mincho typeface is needed for the main gate inscription.')
    chars = '日本ウマ娘トレーニングセンター学園'
    typeface = data.fonts.load(str(font_path))
    text = data.curves.new('Lettering template', 'FONT')
    text.font = typeface
    text.extrude = 0.018
    text.bevel_depth = 0.004
    text.bevel_resolution = 1
    text.resolution_u = 4
    stamp = place('Lettering template', text, entry)
    letters = Mesh()
    for i, glyph in enumerate(chars):
        text.body = glyph
        evaluated = stamp.evaluated_get(bpy.context.evaluated_depsgraph_get())
        mesh = evaluated.to_mesh()
        points = [(p.co.y, -p.co.x, p.co.z) if glyph == 'ー' else p.co[:] for p in mesh.vertices]

        def midpoint(k, points=points):
            values = [p[k] for p in points]
            return (max(values) + min(values)) * 0.5

        top, bottom = max(p[1] for p in points), min(p[1] for p in points)
        size = 0.093 / (top - bottom)
        left, center = midpoint(0), midpoint(1)
        letters.surface(
            gold,
            [
                (2.02 * (x - left) * size, -0.006 - z * 0.18, 0.108 * (8 - i) + (y - center) * size)
                for x, y, z in points
            ],
            [p.vertices[:] for p in mesh.polygons],
        )
        evaluated.to_mesh_clear()
    data.objects.remove(stamp, do_unlink=True)
    data.curves.remove(text)
    data.fonts.remove(typeface)
    letters.install(chars, entry, pos=(6.02, -0.580, 1.577))
    plate = Mesh()
    plate.block(iron, (0, 0, 0), (0.366, 0.05, 1.932))
    plate.block(gold, (0, -0.027, 0), (0.351, 0.009, 1.91))
    plate.block(enamel, (0, -0.032, 0), (0.321, 0.005, 1.88))
    for sign in (-1, 1):
        plate.block(gold, (0.15 * sign, -0.035, 0), (0.003, 0.002, 1.856))
        plate.block(gold, (0, -0.035, 0.928 * sign), (0.305, 0.002, 0.003))
    # Four countersunk rosettes sit clear of the raised lettering.
    for x in (-0.131, 0.131):
        for z in (-0.909, 0.909):
            plate.tube(gold, [(x, y, z) for y in (-0.034, -0.038, -0.041)], [0.017, 0.016, 0.011], 8)
            plate.tube(iron, [(x, -0.04, z), (x, -0.043, z)], [0.008, 0.006], 6)
    tablet = plate.install('Gate • academy tablet', entry, pos=(6.02, -0.545, 1.577), bevel=0.0015)
    tablet.modifiers[0].segments = 1


def lantern(top=False):
    lamp = Mesh()
    # Square pagoda hood on the gate, six-sided head on a fluted street post.
    sides = 4 if top else 6
    phase = pi / sides

    def part(mat, profile):
        lamp.turn(mat, 0, 0, profile, sides, phase=phase, smooth=False)

    part(iron, [(0, 0.198), (0.056, 0.198), (0.09, 0.142), (0.173, 0.115), (0.188, 0.232), (0.238, 0.24)])
    part(gold, [(0.053, 0.199), (0.061, 0.199)])
    part(glass, [(0.237, 0.216), (0.717, 0.235)])
    for j in range(sides):
        a = phase + tau * j / sides
        lamp.tube(iron, [radial(a, 0.219, 0.22), radial(a, 0.242, 0.73)], [0.022, 0.023], 6)
    part(
        iron,
        [
            (0.712, 0.255),
            (0.747, 0.268),
            (0.757, 0.348),
            (0.786, 0.362),
            (0.854, 0.241),
            (0.913, 0.153),
            (0.984, 0.084),
            (1.046, 0.038),
            (1.105, 0.018),
        ],
    )
    part(gold, [(0.745, 0.266), (0.754, 0.272)])
    part(iron, [(0.752, 0.334), (0.764, 0.364), (0.776, 0.368), (0.787, 0.358)])
    part(gold, [(0.754, 0.345), (0.761, 0.365), (0.766, 0.366)])
    # Curled knees carry the light box up from the narrow neck.
    for j in range(sides):
        a = phase + tau * j / sides
        pts = [(0.126, 0.117), (0.175, 0.103), (0.212, 0.115), (0.224, 0.144), (0.222, 0.198)]
        lamp.tube(iron, [radial(a, r, z) for r, z in pts], [0.014, 0.016, 0.016, 0.014, 0.013], 6)
        lamp.turn(gold, *radial(a, 0.226)[:2], [(0.22, 0.026), (0.248, 0.028), (0.26, 0.022)], 8)
    lamp.turn(gold, 0, 0, [(1.087, 0.019), (1.11, 0.028), (1.127, 0.023), (1.143, 0.006)], 10)
    if not top:
        lamp.turn(
            iron,
            0,
            0,
            [
                (-3.96, 0.146),
                (-3.875, 0.146),
                (-3.86, 0.118),
                (-3.8, 0.117),
                (-3.756, 0.103),
                (-3.185, 0.096),
                (-3.17, 0.112),
                (-3.12, 0.111),
                (-3.07, 0.074),
                (-3.012, 0.072),
                (-2.98, 0.085),
                (-2.954, 0.084),
                (-2.93, 0.062),
                (-0.57, 0.048),
                (-0.54, 0.067),
                (-0.512, 0.067),
                (-0.49, 0.05),
                (-0.33, 0.05),
                (-0.184, 0.079),
                (-0.1, 0.141),
                (0, 0.18),
            ],
            18,
        )
        lamp.turn(gold, 0, 0, [(-3.145, 0.115), (-3.131, 0.115)], 24)
        lamp.turn(gold, 0, 0, [(-0.522, 0.068), (-0.509, 0.068)], 24)
        for i in range(14):
            p = radial(i * tau / 14, 0.097)
            lamp.tube(iron, [p - UP * 3.752, p - UP * 3.156], [0.008, 0.006], 6)
    return lamp.model('Entrance lantern' if top else 'Promenade lamp')


def evening(name, pos, group, watt):
    light = data.lights.new(name, 'POINT')
    light.color = (1.0, 0.677, 0.34)
    light.energy = 0.0
    light['night'] = watt
    light.shadow_soft_size = 0.20
    obj = place(name, light, group, pos)
    obj['night'] = watt


def roller():
    gate = Mesh()
    for z in (0.233, 1.36):
        gate.block(iron, (3.375, 0, z), (4.975, 0.167, 0.097))
    for x in (0.94, 3.355, 5.82):
        gate.block(iron, (x, 0, 0.79), (0.088, 0.15, 1.06))
    for x in (2.14, 4.56):
        for i in range(-7, 8):
            gate.block(iron, (x + 0.147 * i, 0, 0.79), (0.034, 0.047, 1.061))
    gate.block(iron, (0.44, 0, 0.234), (0.92, 0.162, 0.098))
    gate.block(iron, (0.047, 0, 0.404), (0.092, 0.161, 0.31))
    gate.tube(iron, [(0.032, 0, 0.525), (0.919, 0, 1.362)], [0.071, 0.071], 4, phase=pi / 4, smooth=False)
    for dx in (0.29, 4.98):
        for j in (-1, 1):
            y = 0.126 * j
            gate.block(silver, (dx, y, 0.204), (0.234, 0.046, 0.067))
            gate.tube(iron, [(dx, y - 0.039, 0.131), (dx, y + 0.039, 0.131)], [0.083, 0.083], 20)
            gate.tube(silver, [(dx, y - 0.045, 0.131), (dx, y + 0.045, 0.131)], [0.038, 0.038], 16)
            gate.tube(gold, [(dx, y - 0.049, 0.131), (dx, y + 0.049, 0.131)], [0.017, 0.017], 10)
    return gate.model('Sliding half gate')


threshold = Mesh()
for y in (0.82 - 0.126, 0.82 + 0.126):
    threshold.block(iron, (0, y, 0.041), (22.8, 0.101, 0.011))
    threshold.block(silver, (0, y, 0.048), (22.79, 0.052, 0.011))
    for i in range(-22, 23):
        for track_side in (-1, 1):
            threshold.turn(silver, 0.50 * i, y + track_side * 0.039, [(0.046, 0.007), (0.049, 0.007)], 8)
threshold.install('Twin guides • steel carriage rails', rail, bevel=0.001)
gate_head = lantern(True)
street_head = lantern(False)
carriage = roller()
for sign in (-1, 1):
    top = pier(sign * 6.02, 0, True)
    pier(sign * 11.50, -2.42)
    pier(sign * 21.50, 0)
    wall_run((sign * 6.23, 0), (sign * 11.5, -2.42), 'Splayed return')
    wall_run((sign * 11.5, -2.42), (sign * 21.5, 0), 'Wing wall')
    wall_run((sign * 21.5, 0), (sign * 26, 0), 'Boundary wall')
    place('Gate • lantern', gate_head, entry, (sign * 6.02, 0, top))
    evening('Gate • pool of light', (sign * 6.02, -0.47, top + 0.521), entry, 313)
    evening('Gate • reflected lantern spill', (sign * 7.45, -1.64, 3.12), entry, 64)
    place('Gate • open carriage', carriage, rail, (5.08 * sign, 0.82, 0), pi if sign < 0 else 0, bevel=0.004)
inscription()

# Continuous pale avenue, warm sett apron and paired pedestrian paths.
slabs = [
    finish(f'Limestone • slab {i}', c, 0.78, shade='bbbca9', scale=4, relief=0.006)
    for i, c in enumerate(('d9dbcd', 'e1e2d4', 'e9e8da', 'e3e4d9'))
]
setts = [
    finish(f'Forecourt • sett {i}', c, 0.74, shade='97513e', scale=9, relief=0.008)
    for i, c in enumerate(('d38e71', 'd28765', 'c38663', 'e1986b'))
]
joints = finish('Sand joints', '696755', 0.91)
path_rng = Random(493)


def flag(mesh, mat, x, y, w, d):
    # The sand bed ends at 35 mm. Socket the rim below that level and
    # describe only the exposed 3 mm quarter-round and the walking surface.
    section = [(0.034, 0), (0.037, 0), (0.039121, 0.000879), (0.04, 0.003)]
    points = [
        (x + i * (w / 2 - inset), y + j * (d / 2 - inset), z)
        for z, inset in section
        for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))
    ]
    faces = [
        (k + i, k + (i + 1) % 4, k + (i + 1) % 4 + 4, k + i + 4)
        for k in (0, 4, 8)
        for i in range(4)
    ]
    mesh.surface(mat, points, [*faces, (12, 13, 14, 15)])


def paving(name, x0, x1, y0, y1, sw, sh, colors, stagger=False):
    floor = Mesh()
    bed = Mesh()
    nx, ny = round((x1 - x0) / sw), round((y1 - y0) / sh)
    sw, sh = (x1 - x0) / nx, (y1 - y0) / ny
    bed.block(joints, ((x0 + x1) / 2, (y0 + y1) / 2, 0.003), (x1 - x0, y1 - y0, 0.064))
    for j in range(ny):
        offset = stagger and j % 2
        for k in range(nx + offset):
            x, w = span(max(x0, x0 + (k - offset * 0.5) * sw), min(x1, x0 + (k + 1 - offset * 0.5) * sw))
            gap = 0.013 if sw >= 0.75 else 0.008
            flag(floor, path_rng.choice(colors), x, y0 + (j + 0.5) * sh, w - gap, sh - gap)
    bed.install(name + ' • bedding', walk)
    floor.install(name, walk)


paving('Avenue • limestone flags', -6, 6, 0, 58, 1.0, 1.0, slabs)
paving('Gate • apron', -12, 12, -3.0, 0, 1.0, 1.0, [base_limestone])
paving('Forecourt • brick setts', -12, 12, -6, -3, 0.40, 0.2, setts, True)
for side in (-1, 1):

    def pair(a, b, side=side):
        return sorted((side * a, side * b))

    paving('Outer sidewalk', *pair(14, 26), -3, 0, 1.0, 1.0, [base_limestone])
    paving('Outer sidewalk', *pair(12, 14), -3.0, 0.0, 1.0, 1.0, [base_limestone])
    paving('Outer brick walk', *pair(12, 14), -6, -5, 0.4, 0.2, setts, True)
    paving('Outer brick walk', *pair(14, 26), -6, -3, 0.4, 0.2, setts, True)
    paving('Side promenade', *pair(8.6, 11.3), 0, 58, 0.9, 0.9, slabs)
    paving('Gate • inner throat', *pair(6, 8.6), 0, 3, 0.86, 1.0, slabs)
    for midpoint in (20, 38, 56):
        paving('Side connection', *pair(6, 8.6), midpoint - 1.5, midpoint + 1.5, 0.86, 1.0, slabs)
        paving('Garden connection', *pair(11.3, 16.7), midpoint - 1.5, midpoint + 1.5, 0.90, 1.0, slabs)
    for y in (10.7, 29.25, 46.62):
        x = 6.54 * side
        place('Avenue • lantern', street_head, walk, (x, y, 3.96))
        evening('Avenue • lamp pool', (x - side * 0.27, y, 4.38), walk, 254)

hoop = Mesh()
pts = [(-0.47, 0, 0.034), (-0.47, 0, 0.671)]
for end in (-1, 1):
    for j in range(9):
        a = (pi if end < 0 else pi / 2) - j * pi / 16
        pts.append((end * 0.348 + 0.122 * cos(a), 0, 0.697 + 0.122 * sin(a)))
pts.append((0.47, 0, 0.034))
hoop.tube(silver, pts, [0.048] * len(pts), 14)
for x in (-0.47, 0.47):
    hoop.turn(iron, x, 0, [(0.042, 0.082), (0.065, 0.082), (0.077, 0.05)], 14)
bar = hoop.model('Brushed steel • pedestrian hoop')

soil = finish('Tree pit • clover turf', '82b141', 0.86, shade='377537', scale=4, relief=0.031)
shade_soil = finish('Loam • hedge borders', '69533a', 0.89, shade='3e3227', scale=9, relief=0.015)
grass_mats = [
    finish(f'Lawn • blade {j}', c, 0.78, leaf=True)
    for j, c in enumerate(('3e8030', '559832', '7aba3d', '91c441', '9dce50'))
]


def grass_patch(seed):
    rng = Random(seed)
    u = rng.uniform
    m = Mesh()
    for _ in range(560):
        origin = Vector((u(-1.12, 1.12), u(-0.50, 0.50), u(0.014, 0.023)))
        hue = rng.randint(0, 4)
        for _ in range(5):
            a = u(0, tau)
            base = origin + radial(a, u(0.008, 0.037))
            axis = radial(a, u(0.028, 0.058), u(0.043, 0.087))
            cross = radial(a + pi / 2, u(0.004, 0.009))
            m.surface(grass_mats[hue], [base - cross, base + cross, base + axis], [(0, 1, 2)])
    return m.model(f'Fine grass • {seed}')


def evergreen(seed):
    """Mounded evergreen border built from overlapping fans of opposite leaves."""
    rng = Random(seed)
    u = rng.uniform
    m = Mesh()
    for j in range(77):
        a = j * 2.4
        r = u(0.16, 0.59)
        origin = radial(a, 0.31 * r, 0.04)
        end = radial(a, r, u(0.57, 0.8) - r * r * 1.02)
        mid = origin.lerp(end, 0.51) + radial(a, 0.08, 0.04)
        m.tube(bark, [origin, mid, end], [0.012, 0.008, 0.004], 4)
        hue = rng.randint(0, 2)
        for i in range(28):
            p = mid.lerp(end, i / 27)
            ang = a + i * 2.4
            mat = greens[min(6, hue + rng.randint(0, 1) + round(i / 13))]
            blade(m, mat, p, ang, u(0.085, 0.149), u(-0.4, 1.1), u(-0.18, 0.18), True)
    return m.model(f'Box hedge • {seed}')


grass = [grass_patch(i) for i in range(2)]
hedge = [evergreen(i) for i in range(3)]
for side in (-1, 1):
    for y in (1.98, 20.0, 38.0, 56.0):
        place('Steel hoop • pedestrian priority', bar, walk, (7.47 * side, y, 0))
    for y0, y1 in ((3, 18.5), (21.5, 36.5), (39.5, 54.5)):
        mid, size = span(y0, y1)
        verge = Mesh()
        verge.block(soil, (7.3 * side, mid, 0.0), (2.405, size - 0.188, 0.048))
        verge.block(shade_soil, (11.964 * side, mid, 0.004), (1.15, size - 0.176, 0.055))
        verge.install('Lawn • planting bed', plants)
        curb = Mesh()
        count = round(size)
        for x in (6.05, 8.55, 11.35, 12.58):
            for j in range(count):
                curb.block(
                    granite,
                    (side * x, y0 + (j + 0.5) * size / count, 0.0395),
                    (0.098, size / count - 0.006, 0.105),
                )
        for y in (y0 + 0.05, y1 - 0.05):
            for i in range(3):
                curb.block(granite, (side * (6.5 + i * 0.8), y, 0.0395), (0.795, 0.098, 0.105))
            curb.block(granite, (side * 11.965, y, 0.0395), (1.126, 0.098, 0.105))
        # A broad chamfer reads at walking height. Keep the uncut block
        # dimensions and joints for the established approach clearance.
        edging = curb.install('Lawn • edging stones', walk, bevel=0.009)
        edging.modifiers[0].segments = 1
        for i in range(count):
            place(
                'Verge • summer grass',
                grass[i % 2],
                plants,
                (side * 7.3, y0 + (i + 0.5) * size / count, 0),
                pi * (i % 2),
            )
        count = round(size / 0.72)
        for i in range(count):
            bush = place(
                'Hedge • clipped box',
                path_rng.choice(hedge),
                plants,
                (side * 11.97, y0 + 0.48 + i * (size - 0.96) / (count - 1), 0),
                path_rng.uniform(0, tau),
            )
            bush.scale = (1.0, 0.95, path_rng.uniform(0.83, 1.09))
    for i, y in enumerate((5.82, 14.27, 25.43, 34.15, 45.15, 51.77)):
        tree(side * 13.945, y, path_rng.uniform(9.4, 12.3), i + 21 * side, group=plants)

# Along the street a pair of square cast-iron grilles protect the root zones.
grille = Mesh()
grille.block(shade_soil, (0, 0, 0.004), (1.99, 1.99, 0.037))
for side in (-1, 1):
    grille.block(iron, (side * 0.982, 0, 0.034), (0.036, 2.0, 0.037))
    grille.block(iron, (0, side * 0.982, 0.034), (1.928, 0.036, 0.037))
for r in (0.745, 0.910):
    grille.tube(iron, [radial(tau * i / 48, r, 0.042) for i in range(49)], [0.016] * 49, 8)
for i in range(64):
    a = i * tau / 64
    extent = 0.976 / max(abs(cos(a)), abs(sin(a)))
    grille.tube(iron, [radial(a, 0.742, 0.043), radial(a, extent, 0.043)], [0.019, 0.023], 6)
tree_pit = grille.model('Street • cast-iron tree grate')
for side in (-1, 1):
    place('Street • tree grate', tree_pit, entry, (side * 13, -4, 0))
    tree(side * 13, -4, 10.55, side * 951, True, plants)
