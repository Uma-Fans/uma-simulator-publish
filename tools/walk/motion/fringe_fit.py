"""Fit a small radial clearance surface to the moving fringe in head space."""
import bpy
import numpy as np
from mathutils import Vector


def shell(points, slug):
    # 20 mm rows, 20 degree spacing in each hemisphere. The minimum
    # reach includes lash thickness and slack for the chord of a triangle.
    theta = np.arange(7) * np.pi / 9
    grid = np.arange(-60, 181, 20)
    x, y, z = points.T
    bounds = np.abs(x)[:, None] * np.sin(theta) + z[:, None] * np.cos(theta)
    thickness = .683 * np.maximum(0, abs(y[None, :] - grid[:, None]) - 8)
    limit = np.ceil(np.max(bounds[None, :, :] - thickness[:, :, None], axis=1))
    # A very long diagonal over the upper brow needs additional slack.
    if slug in ("taiki-shuttle", "tamamo-cross"):
        limit[7:] += 11 if slug == "taiki-shuttle" else 5
    if slug in ("hishi-amazon", "satono-diamond"):
        limit[5:10, 1:5] += 4
    return limit


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t**2 * (3 - 2*t)


def project(xyz, limit):
    x, y, z = xyz.T
    r = np.hypot(x, z)
    angle = np.clip(np.arctan2(abs(x), z)*9/np.pi, 0, 5.99999)
    row = np.clip((y+60)/20, 0, 11.99999)
    j, k = angle.astype(int), row.astype(int)
    t, u = angle-j, row-k
    a = limit[k, j]*(1.-t) + limit[k, j+1]*t
    b = limit[k+1, j]*(1.-t) + limit[k+1, j+1]*t
    lift = np.maximum(0, (a*(1.-u) + b*u + 6.3 - r)*.94)
    lift *= smooth(-51, 12, z) * (1.-smooth(158, 196, y)) * smooth(-80, -39, y)
    scale = lift / np.maximum(r, 8.)
    return np.c_[x*scale, y*0, z*scale]


def moving_hair():
    """All triangles influenced by a hair control, including fixed root corners."""
    for ob in bpy.context.scene.objects:
        if ob.type != 'MESH' or not ob.vertex_groups:
            continue
        slots = {i for i, mat in enumerate(ob.data.materials) if "_hair" in mat.name}
        if not slots:
            continue
        groups = {g.index for g in ob.vertex_groups if g.name.startswith("Sp_He_Hair")}
        moving = {v.index for v in ob.data.vertices if any(g.group in groups and g.weight > .0001 for g in v.groups)}
        faces = [list(p.vertices) for p in ob.data.polygons
                 if p.material_index in slots and any(j in moving for j in p.vertices)]
        if faces:
            yield ob, np.array(faces)


def fit_fringe(arm, limit):
    origin = arm.matrix_world @ arm.data.bones["Head"].head_local
    for ob, faces in moving_hair():
        # UV splits may have separate indices. All copies of the same
        # corner must move the same distance, even at a rigid hair root.
        attached = {tuple(ob.data.vertices[j].co) for j in np.unique(faces)}
        slots = {i for i, mat in enumerate(ob.data.materials) if "_hair" in mat.name}
        hair = {j for p in ob.data.polygons if p.material_index in slots for j in p.vertices}
        ids = [j for j in hair if tuple(ob.data.vertices[j].co) in attached]
        points = np.asarray([ob.matrix_world @ ob.data.vertices[j].co - origin for j in ids]) * 1000
        points = points[:, (0, 2, 1)] * (1, 1, -1)
        inverse = ob.matrix_world.to_3x3().inverted()
        for j, (x, _, z) in zip(ids, project(points, limit)):
            if x or z:
                ob.data.vertices[j].co += inverse @ Vector((x*.001, -z*.001, 0))
        ob.data.update()
