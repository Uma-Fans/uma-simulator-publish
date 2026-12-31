"""Small mesh drafting tools. Local XYZ coordinates are in meters."""

from math import cos, pi, sin, tau

import bpy
from mathutils import Vector

scene = bpy.context.scene
materials = {}


def srgb(h):
    def convert(v):
        s = int(v, 16) / 255
        return s / 12.92 if s <= 0.04045 else ((s + 0.055) / 1.055) ** 2.4

    return tuple(convert(h[k : k + 2]) for k in (0, 2, 4)) + (1,)


def mat(
    name,
    base,
    rough=0.6,
    metal=0.0,
    *,
    grain=0,
    other=None,
    bump=0.0,
    glow=0.0,
    night=None,
    coursing=None,
    floor=False,
):
    m = bpy.data.materials.new(name)
    m.diffuse_color = srgb(base)
    m.use_nodes = True
    nodes, link = m.node_tree.nodes, m.node_tree.links.new
    p = nodes.get("Principled BSDF")

    def new(typ, x, y):
        a = nodes.new("ShaderNode" + typ)
        a.location = (x, y)
        return a

    p.inputs["Base Color"].default_value = srgb(base)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if night is not None or glow:
        p.inputs["Emission Color"].default_value = srgb(base)
        p.inputs["Emission Strength"].default_value = glow
        if night is not None:
            m["night"] = night
    if grain or coursing:
        xy = new("TexCoord", -1260, 180).outputs["Object"]
        if not floor and coursing:
            sep = new("SeparateXYZ", -1070, 260)
            link(xy, sep.inputs[0])
            add = new("Math", -900, 360)
            add.operation = "ADD"
            link(sep.outputs[0], add.inputs[0])
            link(sep.outputs[1], add.inputs[1])
            coord = new("CombineXYZ", -740, 360)
            link(add.outputs[0], coord.inputs[0])
            link(sep.outputs[2], coord.inputs[1])
            xy = coord.outputs[0]
        if coursing:
            tex = new("TexBrick", -500, 450)
            link(xy, tex.inputs[0])
            w, h, mortar, joint, offset = coursing
            tex.offset = offset
            for key, v in [
                ("Color1", srgb(base)),
                ("Color2", srgb(other)),
                ("Mortar", srgb(mortar)),
                ("Scale", 1),
                ("Brick Width", w),
                ("Row Height", h),
                ("Mortar Size", joint),
                ("Mortar Smooth", 0.7),
            ]:
                tex.inputs[key].default_value = v
            out = tex.outputs[0]
            height = tex.outputs["Fac"]
        if grain:
            no = new("TexNoise", -495, -80)
            link(xy, no.inputs[0])
            no.inputs["Scale"].default_value = grain
            no.inputs["Detail"].default_value = 4
            no.inputs["Roughness"].default_value = 0.65
            mix = new("MixRGB", -255, 240)
            if coursing:
                mix.blend_type = "MULTIPLY"
                mix.inputs[0].default_value = 0.23
                link(out, mix.inputs[1])
                link(no.outputs[0], mix.inputs[2])
            else:
                link(no.outputs[0], mix.inputs[0])
                mix.inputs[1].default_value = srgb(base)
                mix.inputs[2].default_value = srgb(other or base)
                height = no.outputs[0]
            out = mix.outputs[0]
        link(out, p.inputs["Base Color"])
        if bump:
            b = new("Bump", -190, -160)
            b.invert = bool(coursing)
            b.inputs["Strength"].default_value = 0.46
            b.inputs["Distance"].default_value = bump
            link(height, b.inputs["Height"])
            link(b.outputs[0], p.inputs["Normal"])
    materials[name] = m
    return m


def glazing(name, tint, percent):
    m = mat(name, tint, 0.12, 0.18)
    n, link = m.node_tree.nodes, m.node_tree.links.new
    p = n.get("Principled BSDF")
    p.inputs["Coat Weight"].default_value = 0.38
    t = n.new("ShaderNodeBsdfTransparent")
    mix = n.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = percent
    link(p.outputs[0], mix.inputs[1])
    link(t.outputs[0], mix.inputs[2])
    light = n.new("ShaderNodeLightPath")
    shadow = n.new("ShaderNodeMixShader")
    link(light.outputs["Is Shadow Ray"], shadow.inputs[0])
    link(mix.outputs[0], shadow.inputs[1])
    link(t.outputs[0], shadow.inputs[2])
    link(shadow.outputs[0], n.get("Material Output").inputs[0])
    t.location = (240, -240)
    mix.location = (450, 110)
    shadow.location = (700, 210)
    light.location = (290, 490)
    n.get("Material Output").location = (945, 210)
    m.diffuse_color = (*srgb(tint)[:3], 0.52)
    m.surface_render_method = "DITHERED"
    return m


def collection(name, parent=None):
    coll = bpy.data.collections.new(name)
    (parent or scene.collection).children.link(coll)
    return coll


def instance(obj, name, loc, rot=0, coll=None, scale=(1, 1, 1)):
    o = obj.copy()
    o.name = name
    (coll or obj.users_collection[0]).objects.link(o)
    o.location = loc
    o.rotation_euler = (0, 0, rot)
    o.scale = scale
    return o


class Mesh:
    """Batch the parts of one architectural unit into an editable mesh."""

    def __init__(self):
        self.v = []
        self.f = []
        self.indices = []
        self.slots = {}
        self.smooth = []

    def add(self, m, vs, fs, smooth=False, *, flat_caps=False):
        off = len(self.v)
        self.v.extend(vs)
        idx = self.slots.setdefault(m, len(self.slots))
        start = len(self.f)
        for face in fs:
            self.f.append(tuple(i + off for i in face))
            self.indices.append(idx)
        if smooth:
            # Lofted sides precede the two planar end caps.
            self.smooth.extend(range(start, len(self.f) - (2 if flat_caps else 0)))

    def box(self, m, x, y, z, w, d, h, ang=0, *, caps=(True, True)):
        a, b, c = w / 2, d / 2, h / 2
        cs, sn = cos(ang), sin(ang)
        ends = [(3, 2, 1, 0), (4, 5, 6, 7)]
        sides = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        self.add(
            m,
            [
                (x + i * cs - j * sn, y + i * sn + j * cs, z + k)
                for k in (-c, c)
                for i, j in [(-a, -b), (a, -b), (a, b), (-a, b)]
            ],
            [face for face, keep in zip(ends, caps, strict=True) if keep] + sides,
        )

    def slab(self, m, x1, x2, y1, y2, z1, z2):
        self.box(m, (x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2, abs(x2 - x1), abs(y2 - y1), abs(z2 - z1))

    def polygon(self, m, points, y, d):
        # points CCW in XZ as viewed from the south
        N = len(points)
        vs = [(x, y + t, z) for t in (-d / 2, d / 2) for x, z in points]
        self.add(
            m,
            vs,
            [tuple(range(N)), tuple(range(2 * N - 1, N - 1, -1))]
            + [(i, i + N, (i + 1) % N + N, (i + 1) % N) for i in range(N)],
        )

    def turn(self, m, x, y, profile, N=24, phase=0, smooth=True, *, flat_caps=False, caps=(True, True)):
        """Revolve a profile. Omit buried start/end discs at shared rings."""
        vs = [
            (x + r * cos(tau * i / N + phase), y + r * sin(tau * i / N + phase), z)
            for z, r in profile
            for i in range(N)
        ]
        fs = [
            (j + i, j + (i + 1) % N, j + (i + 1) % N + N, j + i + N)
            for j in range(0, len(vs) - N, N)
            for i in range(N)
        ]
        if smooth and flat_caps:
            self.smooth.extend(range(len(self.f), len(self.f) + len(fs)))
        if caps[0]:
            fs.append(tuple(reversed(range(N))))
        if caps[1]:
            fs.append(tuple(range(len(vs) - N, len(vs))))
        self.add(m, vs, fs, smooth and not flat_caps)

    def rod(self, m, a, b, r, N=10, top=None, *, flat_caps=False, foot_z=None):
        A, B = Vector(a), Vector(b)
        k = (B - A).normalized()
        u = k.orthogonal().normalized()
        v = k.cross(u)
        vs = [
            co + rad * (u * cos(i * tau / N) + v * sin(i * tau / N))
            for co, rad in [(A, r), (B, r if top is None else top)]
            for i in range(N)
        ]
        if foot_z is not None:
            # Saw a level foot across the slope, following the generators of
            # the cone so each side remains planar even on a tapered leg.
            for i, p in enumerate(vs[:N]):
                edge = vs[N + i] - p
                assert edge.z * (vs[N + i].z - foot_z) > 0
                vs[i] = p + edge * ((foot_z - p.z) / edge.z)
        fs = [(i, (i + 1) % N, (i + 1) % N + N, i + N) for i in range(N)]
        fs.extend((tuple(reversed(range(N))), tuple(range(N, N * 2))))
        self.add(m, vs, fs, True, flat_caps=flat_caps)

    def ell(self, m, x, y, z, rx, ry, rz, N=16, *, phase=0):
        vs = [
            (
                x + rx * sin(i * pi / N) * cos(j * tau / N + phase),
                y + ry * sin(i * pi / N) * sin(j * tau / N + phase),
                z - rz * cos(i * pi / N),
            )
            for i in range(1, N)
            for j in range(N)
        ]
        end = len(vs)
        vs.extend([(x, y, z - rz), (x, y, z + rz)])
        fs = [
            (j + i, j + (i + 1) % N, j + (i + 1) % N + N, j + i + N)
            for j in range(0, end - N, N)
            for i in range(N)
        ]
        for i in range(N):
            fs.extend([(end, (i + 1) % N, i), (end + 1, end - N + i, end - N + (i + 1) % N)])
        self.add(m, vs, fs, True)

    def frustum(self, m, x, y, za, zb, w, d, w2, d2):
        vs = [
            (x + a * aa / 2, y + b * bb / 2, z)
            for z, aa, bb in [(za, w, d), (zb, w2, d2)]
            for a, b in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        ]
        self.add(m, vs, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])

    def arch(self, m, x, y, z, r, h, w, d, N=24, a=0, b=pi):
        pts = [
            (x + (r + dw) * cos(t), y + yy, z + (h + dw) * sin(t))
            for t in (a + (b - a) * i / N for i in range(N + 1))
            for dw, yy in [(0, -d / 2), (w, -d / 2), (w, d / 2), (0, d / 2)]
        ]
        fs = [
            (j + i, j + (i + 1) % 4, j + (i + 1) % 4 + 4, j + i + 4)
            for j in range(0, N * 4, 4)
            for i in range(4)
        ]
        self.add(m, pts, fs + [(3, 2, 1, 0), tuple(range(N * 4, N * 4 + 4))])

    def finish(self, name, coll, loc=(0, 0, 0), rot=0, bevel=0):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.v, [], self.f)
        for m in self.slots:
            mesh.materials.append(m)
        mesh.polygons.foreach_set("material_index", self.indices)
        for i in self.smooth:
            mesh.polygons[i].use_smooth = True
        mesh.update()
        o = bpy.data.objects.new(name, mesh)
        coll.objects.link(o)
        o.location = loc
        o.rotation_euler.z = rot
        if bevel:
            mod = o.modifiers.new("Edge highlights", "BEVEL")
            mod.width = bevel
            mod.segments = 2
            mod.harden_normals = True
            mod.limit_method = "ANGLE"
            mod.angle_limit = 0.52
        return o


def lamp(name, coll, loc, watts, night, color, radius=0.3, kind="POINT"):
    dat = bpy.data.lights.new(name, kind)
    dat.energy = watts
    dat.color = color
    o = bpy.data.objects.new(name, dat)
    coll.objects.link(o)
    o.location = loc
    if kind == "AREA":
        dat.shape = "DISK"
        dat.size = radius
    else:
        dat.shadow_soft_size = radius
    o["night"] = night
    return o


# Primary architectural finishes. Texture periods are defined in meters.
ivory = mat("Limed limestone • dressings", "fff9e6", grain=7, other="e7dfcd", bump=0.004)
trim = mat("Enamel • pearl", "fffdf5", 0.31)
shade = mat("Silver granite • ashlar", "beb6a3", grain=10, other="e4deca", bump=0.01)
brick = mat(
    "School • honey brick",
    "e9ad64",
    grain=14,
    other="c7854d",
    bump=0.012,
    coursing=(0.31, 0.133, "d7b494", 0.0038, 0.5),
)
roof = mat("Zinc • summer blue", "3278b3", 0.42, 0.22, grain=1.2, other="5295c8", bump=0.002)
seam = mat("Zinc • rolled edge", "82b7d4", 0.28, 0.37)
navy = mat("Deep indigo soffit", "294966", 0.43)
gold = mat("Gilt • polished rim", "ffd47b", 0.25, 0.63)
bronze = mat("Bell bronze", "bf8444", 0.32, 0.77)
iron = mat("Blackened brass", "253744", 0.29, 0.53)
glass = glazing("Sky glass • blue reflection", "82c1df", 0.42)
clear = glazing("Opening lights • clear", "86aabe", 0.78)
oak = mat("Joinery • oiled oak", "825131", 0.53, grain=4, other="b37944", bump=0.002)
teak = mat("Joinery • walnut", "573023", 0.5, grain=6, other="835637", bump=0.002)
lime = mat("Wall • pale lime plaster", "fff2d9", grain=7, other="e8ddcf", bump=0.003)
sage = mat("Dado • celery", "a0bfa9")
tile = mat(
    "Square granite flags",
    "d7d7c9",
    0.75,
    grain=16,
    other="ece8d7",
    bump=0.018,
    coursing=(1, 1, "898c85", 0.007, 0),
    floor=True,
)
paving = mat(
    "Court • staggered sandstone",
    "eae4d0",
    grain=18,
    other="cfc9bb",
    bump=0.012,
    coursing=(0.68, 0.35, "97938b", 0.005, 0.5),
    floor=True,
)
sill = mat("Limestone • pale graphite", "879496")
bulb = mat("Lantern • milk glass", "fff0cd", 0.24, glow=0.48, night=8)
