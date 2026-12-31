"""Sports collections, material palette, mesh primitives and shared placement helpers."""

from math import cos, pi, sin, tau
from random import Random

import bpy
from mathutils import Euler, Matrix, Vector


def district(label, parent=None):
    c = bpy.data.collections.new(label)
    (parent or bpy.context.scene.collection).children.link(c)
    return c


sport = district("Sports precinct")
race = district("Training • nested courses", sport)
arena = district("Training • spectator terraces", sport)
towers = district("Training • lights & observation", sport)
theatre = district("Performance • outdoor amphitheatre", sport)
court = district("Sports • indoor arena", sport)
aquatic = district("Sports • swimming & diving", sport)
tennis = district("Sports • outdoor courts", sport)
fitness = district("Sports • weight training", sport)


def rgb(code):
    return tuple(((c / 255 + 0.055) / 1.055) ** 2.4 if c > 10 else c / 3294.6 for c in bytes.fromhex(code)) + (1,)


def mat(name, colour, rough=0.55, metal=0.0, *, shade=None, scale=1.0, bump=0.0, glow=0.0, glass=0.0):
    m = bpy.data.materials.new("Athletics • " + name)
    m.diffuse_color = rgb(colour)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    link = m.node_tree.links.new
    p = nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = rgb(colour)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if shade or bump:
        geo = nodes.new("ShaderNodeNewGeometry")
        geo.location = -1000, 0
        n = nodes.new("ShaderNodeTexNoise")
        n.location = -760, 100
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = 5
        n.inputs["Roughness"].default_value = 0.7
        link(geo.outputs["Position"], n.inputs["Vector"])
        if shade:
            ramp = nodes.new("ShaderNodeValToRGB")
            ramp.location = -460, 150
            for stop, val, x in zip(ramp.color_ramp.elements, (colour, shade), (0.29, 0.71)):
                stop.position, stop.color = x, rgb(val)
            link(n.outputs["Fac"], ramp.inputs["Fac"])
            link(ramp.outputs["Color"], p.inputs["Base Color"])
        if bump:
            fine = nodes.new("ShaderNodeTexNoise")
            fine.location = -730, -330
            fine.inputs["Scale"].default_value = 94 if scale < 0.75 else 45
            fine.inputs["Detail"].default_value = 3
            link(geo.outputs["Position"], fine.inputs["Vector"])
            b = nodes.new("ShaderNodeBump")
            b.location = -420, -300
            b.inputs["Distance"].default_value = bump
            b.inputs["Strength"].default_value = 0.49
            link(fine.outputs["Fac"], b.inputs["Height"])
            link(b.outputs["Normal"], p.inputs["Normal"])
    if glow:
        p.inputs["Emission Color"].default_value = rgb(colour)
        p.inputs["Emission Strength"].default_value = glow
    if glass:
        tr = nodes.new("ShaderNodeBsdfTransparent")
        tr.location = 60, 300
        tr.inputs[0].default_value = (0.89, 0.95, 0.99, 1)
        mix = nodes.new("ShaderNodeMixShader")
        mix.location = 340, 180
        link(p.outputs[0], mix.inputs[1])
        link(tr.outputs[0], mix.inputs[2])
        mix.inputs[0].default_value = glass
        output = nodes.get("Material Output")
        output.location = 610, 135
        link(mix.outputs[0], output.inputs["Surface"])
        m.diffuse_color = (*rgb(colour)[:3], 1 - glass)
        if hasattr(m, "surface_render_method"):
            m.surface_render_method = "DITHERED"
    return m


rail = mat("Chalk white enamel", "fbfcf8", 0.26, 0.16)
cream = mat("Limestone", "f9f1dd", shade="eee5d1", scale=2, bump=0.001)
steel = mat("Powder blue steel", "8ba8ba", 0.32, 0.46)
iron = mat("Deep sea green", "245745", 0.34, 0.46)
lead = mat("Gunmetal", "354456", 0.31, 0.61)
glass = mat("Tinted glazing", "799ec4", 0.13, 0.56, glass=0.71)
silver = mat("Stainless", "b6c2cc", 0.21, 0.82)
black = mat("Rubber", "1f2836", 0.48)
red = mat("Vermilion", "cf3a29", 0.29, 0.21)
gold = mat("Gilt", "dea852", 0.28, 0.73)
light = mat("Pearl diffuser", "ffe3b8", 0.24, glow=3.4)
light["night"] = 9.1
flood = mat("Stadium reflectors", "f1faff", 0.19, glow=0.19)
flood["night"] = 11
rock = mat("White concrete", "bdcad1", shade="e0e3df", scale=1.2, bump=0.001)
stone = mat("Bluestone", "889ca8", shade="a4b2bc", scale=3, bump=0.002)
brick = mat("Pressed terracotta", "964c42", shade="c06d4b", scale=9, bump=0.002)
wood = mat("Jarrah", "8b4228", shade="bd7352", scale=4, bump=0.001)
oak = mat("Rift oak", "c28046", 0.36, shade="e5af6d", scale=1.6, bump=0.0004)
roof = mat("Verdigris zinc", "276071", 0.39, 0.37, shade="388d93", scale=0.31)
brass = mat("Brushed brass", "a77338", 0.29, 0.51)
step = mat("Stair edging", "e4eae3", 0.4)
concrete = mat("Concourse", "c0bbae", shade="ded5c5", scale=0.8, bump=0.003)
rnd = Random(597)


class Part:
    """Build whole architectural elements with a small material palette."""

    def __init__(self):
        self.v, self.f, self.m, self.ids, self.smooth = [], [], {}, [], []

    def add(self, verts, faces, m, smooth=()):
        base = len(self.v)
        self.v.extend(verts)
        i = self.m.setdefault(m, len(self.m))
        self.smooth.extend(len(self.f) + idx for idx in smooth)
        for face in faces:
            self.f.append(tuple(base + j for j in face))
            self.ids.append(i)

    def quad(self, a, b, c, d, m):
        self.add((a, b, c, d), [(0, 1, 2, 3)], m)

    def cube(self, pos, size, m, rot=None):
        x, y, z = pos
        a, b, c = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        pts = [
            (-a, -b, -c),
            (a, -b, -c),
            (a, b, -c),
            (-a, b, -c),
            (-a, -b, c),
            (a, -b, c),
            (a, b, c),
            (-a, b, c),
        ]
        if rot is not None:
            r = rot if isinstance(rot, Matrix) else Euler(rot).to_matrix()
            pts = [r @ Vector(p) for p in pts]
        self.add(
            ((x + i, y + j, z + k) for i, j, k in pts),
            ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)),
            m,
        )

    def beam(self, a, b, width, depth, m):
        v = Vector(b) - Vector(a)
        self.cube(
            (Vector(a) + Vector(b)) * 0.5,
            (width, depth, v.length),
            m,
            v.to_track_quat("Z", "Y").to_matrix(),
        )

    def rod(self, a, b, r, m, n=8, top=None):
        a, b = Vector(a), Vector(b)
        axis = (b - a).normalized()
        u = axis.orthogonal().normalized()
        v = axis.cross(u)
        verts = [
            center + (u * cos(i * tau / n) + v * sin(i * tau / n)) * s
            for center, s in ((a, r), (b, top if top is not None else r))
            for i in range(n)
        ]
        faces = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        faces.extend((tuple(reversed(range(n))), tuple(range(n, n * 2))))
        self.add(verts, faces, m, range(n))

    def pole(self, x, y, lo, hi, r, m, n=10, top=None):
        self.rod((x, y, lo), (x, y, hi), r, m, n, top)

    def profile(self, slices, m, closed=False):
        """Counterclockwise sections viewed from the far end of the extrusion."""
        n = len(slices[0])
        L = len(slices)
        faces = [
            (i * n + j, i * n + (j + 1) % n, ((i + 1) % L) * n + (j + 1) % n, ((i + 1) % L) * n + j)
            for i in range(L if closed else L - 1)
            for j in range(n)
        ]
        if not closed:
            faces.extend((tuple(reversed(range(n))), tuple(range((L - 1) * n, L * n))))
        self.add([v for s in slices for v in s], faces, m)

    def finish(self, c, name, pos=(0, 0, 0), ang=0, bev=0):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.v, [], self.f)
        for material in self.m:
            mesh.materials.append(material)
        mesh.polygons.foreach_set("material_index", self.ids)
        for i in self.smooth:
            mesh.polygons[i].use_smooth = True
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        c.objects.link(obj)
        obj.location = pos
        obj.rotation_euler.z = ang
        if bev:
            mod = obj.modifiers.new("Dressed edges", "BEVEL")
            mod.width, mod.segments, mod.harden_normals = bev, 2, True
        return obj


def copy(o, c, pos, angle=0):
    new = o.copy()
    c.objects.link(new)
    new.location = pos
    new.rotation_euler.z = angle
    return new


def row(part, c, label, places, bev=0):
    first = None
    for pos, angle in places:
        if first is None:
            first = part.finish(c, label, pos, angle, bev)
        else:
            copy(first, c, pos, angle)
    return first


def signage(c, name, value, pos, size, angle, material):
    data = bpy.data.curves.new(name, "FONT")
    data.body = str(value)
    data.size, data.align_x, data.align_y = size, "CENTER", "CENTER"
    data.extrude = 0.002
    data.materials.append(material)
    ob = bpy.data.objects.new(name, data)
    c.objects.link(ob)
    ob.rotation_euler = (pi / 2, 0, angle)
    ob.location = pos


def steps(p, center, w, going, rise, n, z0=0):
    for i in range(n):
        z = rise * (i + 1)
        y = center[1] + going * (i + 0.5)
        p.cube((center[0], y, z0 + z * 0.5), (w, abs(going), z), rock)
        p.cube((center[0], y - going * 0.37, z0 + z + 0.004), (w, 0.044, 0.009), step)


def balustrade(p, a, b, n, z, h=1.08, *, shared_ends=False):
    x, y = a
    dx, dy = b[0] - x, b[1] - y
    for i in range(1, n) if shared_ends else range(n + 1):
        X, Y = x + dx * i / n, y + dy * i / n
        p.cube((X, Y, z + h * 0.5), (0.054, 0.054, h), steel)
        p.cube((X, Y, z + 0.015), (0.13, 0.13, 0.03), silver)
    for f in (0.38, 0.68, 1):
        p.rod((x, y, z + h * f), (b[0], b[1], z + h * f), 0.032 if f == 1 else 0.016, rail)


def luminaire(c, label, pos, power, width):
    lamp = bpy.data.lights.new(label, "AREA")
    lamp.energy = power
    lamp.shape = "DISK"
    lamp.size = width
    lamp.color = (1, 0.86, 0.7)
    obj = bpy.data.objects.new(label, lamp)
    c.objects.link(obj)
    obj.location = pos


# Four nested lanes and the short warmup loops share the same centreline definition.
H = 124.0
CY = 307.5
dirt = mat("Harrowed earth", "8d4e31", 0.89, shade="d9925b", scale=1.27, bump=0.017)
sand = mat("River sand", "b79668", 0.85, shade="f4d297", scale=0.93, bump=0.011)
green = mat("Bermuda grass", "2f7b21", 0.84, shade="8cc343", scale=0.76, bump=0.014)
grass = mat("Irish rye", "267427", 0.84, shade="7dbd41", scale=0.86, bump=0.014)
turf = mat("Clover", "285f2d", 0.86, shade="67a341", scale=0.71, bump=0.014)
apron = mat("Inner cinder", "a86745", 0.79, shade="d49657", scale=0.9, bump=0.014)
yellow = mat("Canary safety posts", "f8ab20", 0.36, 0.2)
