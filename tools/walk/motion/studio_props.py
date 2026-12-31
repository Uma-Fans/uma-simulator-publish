"""Shared coordinates, keyframes and equipment from the Godot recording."""

from collections import defaultdict
from math import pi

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

AXES = Matrix.Rotation(pi / 2, 4, 'X')
I = Matrix.Identity(4)
T = Matrix.Translation
ENTRIES = ('dive', 'plunge', 'ladder', 'splash', 'runin')


def matrix(row):
    return AXES @ Matrix(np.vstack((np.array(row[2:]).reshape(3, 4), [0, 0, 0, 1])))


def material(rgb):
    key = "Studio " + rgb
    if key not in bpy.data.materials:
        tint = bpy.data.materials.new(key)
        tint.diffuse_color = tuple((int(rgb[i:i+2], 16)/255)**2.2 for i in (0, 2, 4)) + (1.,)
    return bpy.data.materials[key]


def mesh(name, points, faces, palette, colors):
    data = bpy.data.meshes.new(name)
    data.from_pydata(points, [], faces)
    for color in palette:
        data.materials.append(material(color))
    if len(palette) > 1:
        data.polygons.foreach_set("material_index", np.asarray(colors, dtype=np.int32))
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.data.collections["Playback set"].objects.link(obj)
    return obj


def blocks(name, items):
    points, faces, palette, colors = [], [], [], []
    for rgb, pos, span in items:
        if rgb not in palette:
            palette.append(rgb)
        base = len(points)
        for i in range(8):
            points.append(tuple(pos[j] + (.5 if i & 1 << j else -.5)*span[j] for j in range(3)))
        for face in [(0, 4, 6, 2), (1, 3, 7, 5), (0, 1, 5, 4), (2, 6, 7, 3), (0, 2, 3, 1), (4, 5, 7, 6)]:
            faces.append([i+base for i in face])
            colors.append(palette.index(rgb))
    return mesh(name, points, faces, palette, colors)


def curves(obj, frames, fields):
    """Write sampled vectors in one pass. Discontinuities only occur at shot cuts."""
    slot_type = obj.id_type
    action = bpy.data.actions.new("Set   /   " + obj.name)
    slot = action.slots.new(id_type=slot_type, name=obj.name)
    bag = action.layers.new("Motion").strips.new(type='KEYFRAME').channelbags.new(slot=slot)
    for field, cols in fields.items():
        values = np.atleast_2d(np.array(cols, dtype=np.float32).T)
        mode = "CONSTANT" if field.startswith("hide_") else "LINEAR"
        interpolation = bpy.types.Keyframe.bl_rna.properties["interpolation"].enum_items[mode].value
        for i, col in enumerate(values):
            fc = bag.fcurves.new(field, index=i)
            points = fc.keyframe_points
            points.add(len(frames))
            points.foreach_set("co", np.column_stack((frames, col)).astype('f').ravel())
            points.foreach_set("interpolation", np.full(len(frames), interpolation, dtype='i'))
            fc.update()
    obj.animation_data_create()
    obj.animation_data.action = action
    obj.animation_data.action_slot = slot


def place(obj, frames, matrices, show=True):
    obj.rotation_mode = 'QUATERNION'
    transforms = [m.decompose() for m in matrices]
    loc, rot, scale = (np.array(v) for v in zip(*transforms))
    flips = (rot[1:]*rot[:-1]).sum(-1) < 0
    rot[1:] *= np.cumprod(np.where(flips, -1, 1))[:, None]
    cols = {"location": loc, "rotation_quaternion": rot, "scale": scale}
    if show:
        # Place a hidden key at each end, also around temporarily removed props.
        indices = {frame: i for i, frame in enumerate(frames)}
        visible = set(indices)
        for t in frames:
            indices.setdefault(t - 1, indices[t])
            indices.setdefault(t + 1, indices[t])
        frames = sorted(indices)
        order = [indices[t] for t in frames]
        cols = {name: data[order] for name, data in cols.items()}
        cols["hide_render"] = cols["hide_viewport"] = [int(t not in visible) for t in frames]
    curves(obj, frames, cols)


def props(take):
    tracks = defaultdict(dict)
    for frame, row in enumerate(take.meta, 1):
        for node, part in row.get("parts", {}).items():
            tracks[node, part[0]][frame] = part
    for (_, index), keys in tracks.items():
        info, pos, tri, target = take.geometry[index]
        name = info["label"]
        mats = [matrix(v) for v in keys.values()]
        colors = info.get("colors")
        if name in ["Bed", "Stack"]:
            # The game batches complete dorm rooms and rows of books. Show only
            # the selected bed and nearest volumes. BVH uses uncut geometry.
            mat = np.array(mats[len(mats)//2])
            pts = (pos @ mat[:3, :3].T + mat[:3, 3])[tri].mean(1)
            x, y, z = pts.T
            keep = (abs(x) < .61) & (abs(y) < 1.13) & (z < 1.23) if name == "Bed" else (
                    (x > -.08) & (x < .34) & (z < 1.195))
            tri = tri[keep]
            if colors is not None:
                colors = colors[keep]
        palette = info.get("palette") or [info["tint"] or '83a6bc']
        obj = mesh(name, pos.tolist(), tri[:, ::-1].tolist(), palette, colors)
        frames = list(keys)
        place(obj, frames, mats)
        if info["shape"]:
            obj.shape_key_add(name="Rest")
            fit = obj.shape_key_add(name="Frame fit")
            fit.data.foreach_set("co", target.ravel())
            curves(obj.data.shape_keys, frames, {fit.path_from_id("value"): [v[1] for v in keys.values()]})


def level_frame(row):
    # Capture is relative to Facing. Bike and rider inherit the same roll.
    # Keep the deck and cameras level with the actual world horizon.
    up = Quaternion(row["root"][3:]).inverted() @ Vector((0, 1, 0))
    return Vector((0, 0, 1)).rotation_difference(Vector((up.x, -up.z, up.y))).to_matrix().to_4x4()
