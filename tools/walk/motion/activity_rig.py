"""Read the fixed-tick activity recorder on the imported Blender armature."""
import json
from pathlib import Path

import bpy
import numpy as np
from bake_motion import import_rig
from face_fit import fit as fit_sockets
from mathutils import Quaternion, Vector


class Samples:
    def __init__(self, source):
        path = Path(source)
        info = json.loads(path.read_text())
        self.slug = info["slug"]
        self.fitted = info.get("fitted", True)
        self.clips = dict(sorted(info["clips"].items(), key=lambda item: item[1]["start"]))
        self.bones = info["bones"]
        self.fps = info["fps"]
        self.frames = info["frames"]
        self.meta = info["metadata"]
        self.geometry = []
        for obj in info.get("geometry", []):
            with path.with_suffix(".props").open("rb") as stream:
                stream.seek(obj["offset"])
                pos = np.fromfile(stream, dtype="<f4", count=3*obj["count"]).reshape(-1, 3)
                tris = np.fromfile(stream, dtype="<i4", count=obj["indices"]).reshape(-1, 3)
                end = np.fromfile(stream, dtype="<f4", count=pos.size).reshape(-1, 3) if obj["shape"] else pos
                if obj.get("palette"):
                    obj["colors"] = np.fromfile(stream, dtype="u1", count=len(tris))
            self.geometry.append((obj, pos, tris, end))
        data = np.fromfile(path.with_suffix(".f32"), dtype="<f4").reshape(self.frames, 3 + len(self.bones)*4)
        self.shift = data[:, :3]
        self.turns = data[:, 3:].reshape(self.frames, len(self.bones), 4)
        self.slides = np.zeros((*self.turns.shape[:2], 3), dtype=np.float32)
        self.facial = info.get("facial", 0)
        if self.facial:
            raw = np.fromfile(path.with_suffix(".face"), dtype="<f4")
            self.slides[:, -self.facial:] = raw.reshape(self.frames, self.facial, 3)
        lookup = {name: j for j, name in enumerate(self.bones)}
        self.gathers = np.ones(self.turns.shape[:2], dtype=np.float32)
        for i, row in enumerate(self.meta):
            for name, point in row.get("offsets", row.get("cloth", {})).items():
                self.slides[i, lookup[name]] = point
            for name, factor in row.get("gathers", {}).items():
                self.gathers[i, lookup[name]] = factor
        self.xyz = None
        if self.meta:
            self.xyz = np.fromfile(path.with_suffix(".xyz"), dtype="<f4").reshape(self.frames, len(self.bones), 3)
        if not self.frames or not np.isfinite(data).all() or self.fps != 60:
            raise ValueError(f"Invalid fixed-tick recording in {path}")

    def equipment(self, frame, labels):
        for row in self.meta[frame].get("parts", {}).values():
            info, pos, tris, target = self.geometry[row[0]]
            if info["label"] in labels:
                affine = np.array(row[2:]).reshape(3, 4)
                points = (pos + (target-pos)*row[1]) @ affine[:, :3].T + affine[:, 3]
                yield info["label"], points[:, [0, 2, 1]] * (1, -1, 1), tris


class Rig:
    def __init__(self, samples, arm=None):
        if arm is None:
            bpy.ops.wm.read_factory_settings(use_empty=True)
            arm = import_rig(bpy.context.scene, samples.slug)
        if samples.facial:
            fit_sockets(arm, samples.slug)
        self.arm = arm
        self.bones = [arm.pose.bones[name] for name in samples.bones]
        self.hip = arm.pose.bones["Hip"]
        self.inverse = (arm.matrix_world @ self.hip.bone.matrix_local).to_3x3().inverted()
        self.axes = [(arm.matrix_world @ b.bone.matrix_local).to_quaternion() for b in self.bones]
        self.samples = samples
        self.slides = {j: (arm.matrix_world @ self.bones[j].bone.matrix_local).to_3x3().inverted()
                       for j in np.flatnonzero((samples.slides != 0).any(axis=(0, 2)))}
        self.panels = np.flatnonzero((samples.gathers != 1).any(axis=0))
        self.rotated = [(b, axis, i) for i, (b, axis) in enumerate(zip(self.bones, self.axes))
                        if i < len(self.bones)-samples.facial or np.any(samples.turns[:, i, 1:])]
        for bone in self.bones:
            bone.rotation_mode = 'QUATERNION'

    def apply(self, frame):
        self.hip.location = self.inverse @ Vector(self.samples.shift[frame])
        for bone, basis, i in self.rotated:
            q = self.samples.turns[frame, i]
            bone.rotation_quaternion = basis.inverted() @ Quaternion(q) @ basis
        for j, local in self.slides.items():
            self.bones[j].location = local @ Vector(self.samples.slides[frame, j])
        for j in self.panels:
            self.bones[j].scale = (float(self.samples.gathers[frame, j]),) * 3
        bpy.context.view_layer.update()

    def error(self, frame):
        if self.samples.xyz is None:
            raise ValueError("Use check_activities.gd --verify for joint verification")
        world = self.arm.matrix_world
        actual = np.array([world @ b.head for b in self.bones])
        return np.linalg.norm(actual - self.samples.xyz[frame], axis=1)
