"""Calibrate the animated eye surfaces from the actual Blender skins.

All calculations use millimetres in the head's rest frame (+Z forward).
The distributed GLBs remain untouched. A private copy of the socket is
fitted on bind in Godot, and the same fit is used on the review armature.
"""
import argparse
import json
import re
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_motion import import_rig, resource_header
from fringe_fit import fit_fringe, shell

OUTPUT = Path(__file__).resolve().parents[3] / "game/main/animation/baked/face_profiles.tres"
CONTROLS = ([f"Eye_up_{i:02d}" for i in (*range(1, 6), *range(11, 16))]
            + [f"Eye_bottom_{i:02d}" for i in range(1, 5)]
            + [f"Eye_sub_{i:02d}" for i in range(1, 5)]
            + ["Eye_double_01", "Eye_double_02", "Eye_middle_01", "Eyelashes"])
# Last millimetres at the canthus, checked with oblique views of each closed lid.
CORNERS = {
    "admire-vega": {"Eye_bottom_02": 4.3, "Eye_bottom_01": 2.8},
    "daiwa-scarlet": {"Eye_up_15": 3.5, "Eye_up_14": -1.2, "Eye_bottom_03": 1.2},
    "tamamo-cross": {"Eye_up_14": -3.8},
    "darley-arabian": {"Eye_up_15": 1.9},
}


def components(faces, count):
    """Separate the skin, floating lashes, sclera, iris and fine creases."""
    labels = np.arange(count)
    for face in faces:
        a, b, c = labels[face]
        if a != b:
            labels[labels == b] = a
        if b != c:
            labels[labels == c] = a
    return labels


class Skin:
    def __init__(self, arm):
        origin = arm.matrix_world @ arm.data.bones["Head"].head_local
        points, faces, weights, material = [], [], [], []
        self.parts = []
        for ob in bpy.context.scene.objects:
            if ob.type != 'MESH' or not ob.vertex_groups:
                continue
            slots = [i for i, mat in enumerate(ob.data.materials)
                     if "_face" in mat.name or "_eye" in mat.name]
            if not slots:
                continue
            groups = [v.name for v in ob.vertex_groups]
            mapping = {}
            for poly in ob.data.polygons:
                if poly.material_index not in slots:
                    continue
                tri = []
                for j in poly.vertices:
                    if j not in mapping:
                        v = ob.data.vertices[j]
                        mapping[j] = len(points)
                        rel = ob.matrix_world @ v.co - origin
                        points.append((rel.x, rel.z, -rel.y))
                        weights.append({groups[g.group]: g.weight for g in v.groups})
                    tri.append(mapping[j])
                faces.append(tri)
                material.append("_eye" in ob.data.materials[poly.material_index].name)
            self.parts.append((ob, mapping))
        self.xyz = np.asarray(points) * 1000
        self.weights = weights
        self.dominant = np.array([max(w, key=w.get, default="") for w in weights])
        self.faces = np.asarray(faces)
        self.iris = np.asarray(material)
        self.comp = components(self.faces, len(points))
        self.surface = np.unique(self.faces[~self.iris])

    def fit(self, delta):
        for ob, mapping in self.parts:
            axis = ob.matrix_world.to_3x3().inverted() @ Vector((0, -.001, 0))
            for v, j in mapping.items():
                if delta[j]:
                    ob.data.vertices[v].co += axis * float(delta[j])
            ob.data.update()


class Socket:
    def __init__(self, skin, side):
        self.side = side
        self.sign = 1 if side == "L" else -1
        pick = skin.dominant == "Eye_" + side
        iris = self.iris = skin.xyz[pick]
        self.tangent = np.linalg.lstsq(np.c_[iris[:, :2], np.ones(len(iris))], iris[:, 2], rcond=None)[0]
        x, y, z = skin.xyz.T
        depth = z - np.c_[x, y, np.ones(len(x))] @ self.tangent
        x = x * self.sign
        candidates = []
        for c in np.unique(skin.comp[skin.surface]):
            v = np.flatnonzero(skin.comp == c)
            if (7 <= len(v) <= 24 and x[v].min() > 10 and np.ptp(x[v]) > 26
                    and np.ptp(y[v]) > 11 and -6 < depth[v].mean() < -.01):
                candidates.append(v)
        if len(candidates) != 1:
            raise ValueError("Check the sclera topology on side " + side)
        self.white = w = candidates[0]
        centre = skin.xyz[w].mean(0)
        self.seed = skin.xyz[w[np.argmin(np.linalg.norm(skin.xyz[w]-centre, axis=1))]]
        self.front = depth[pick].max() + .31
        self.back = depth[pick].min() - 2.41
        # Deep, inward-facing returns under the painted rims cut through
        # the iris even at rest. Keep their screen coordinates, skin and UVs.
        lo = (iris * (self.sign, 1, 1)).min(0)
        hi = (iris * (self.sign, 1, 1)).max(0)
        self.bounds = (lo[0]-10, hi[0]+10, lo[1]-12, hi[1]+16)
        near = ((x > lo[0]-10) & (x < hi[0]+10) & (y > lo[1]-12)
                & (y < hi[1]+16) & (depth >= -10.5))
        near[w] = False
        indices = skin.surface[near[skin.surface]]
        self.delta = np.zeros(len(skin.xyz))
        self.delta[indices] = np.maximum(0, self.front-depth[indices])
        self.delta[w] = np.minimum(0, self.back-depth[w])

    def close(self, skin, slug):
        """Fit a single smooth lash line using the real vertex influences."""
        x, y, z = skin.xyz.T
        x = x * self.sign
        xc, yc, zc = self.iris.mean(0)
        yc = (self.iris[:, 1].min() + self.iris[:, 1].max()) * .5
        height = np.ptp(self.iris[:, 1])
        names = [k + "_" + self.side for k in CONTROLS]
        w = np.array([[row.get(k, 0) for k in names] for row in skin.weights])
        near = (w.sum(1) > .13) & (x > 12) & (z > zc-24) & (abs(y-yc) < height*.96)
        ids, counts = np.unique(skin.comp, return_counts=True)
        sizes = dict(zip(ids, counts))
        islands = np.unique(skin.comp[near])
        main = max(islands, key=sizes.get)
        fs = skin.faces[skin.comp[skin.faces[:, 0]] == main]
        edges, n = np.unique(np.sort(np.vstack((fs[:, :2], fs[:, 1:], fs[:, [2, 0]])), axis=1),
                             axis=0, return_counts=True)
        rim = np.isin(np.arange(len(x)), edges[n == 1]) & (w.sum(1) > .65)
        lash = np.zeros(len(x), bool)
        crease = lash.copy()
        for island in islands:
            if island in (main, skin.comp[self.white[0]]):
                continue
            part = skin.comp == island
            if np.all(np.char.startswith(skin.dominant[part], 'Eye_bottom_01')) and part.sum() > 16:
                continue
            if np.any(np.char.startswith(skin.dominant[part], 'Eye_double_')):
                crease |= part
            else:
                lash |= part
        u = np.clip((x-xc*self.sign-1)/23, -1.18, 1.27)
        band = yc - .22*height + u**2*3.8 + u*.7
        bottom = w[:, [i for i, k in enumerate(names) if 'bottom' in k]].sum(1)
        inner = w[:, [i for i, k in enumerate(names) if 'up_1' in k]].sum(1)
        target = band + .76 - 3.5*inner + np.clip((y-yc)*.035, -.6, .85) + 2.6*bottom
        target[crease] = band[crease] + .38*(y[crease]-band[crease])
        sel = (rim | lash | crease) & near
        priority = (.6*rim + lash + .75*crease)[sel]
        a = np.vstack((w[sel]*priority[:, None], .15*np.eye(len(names))))
        b = np.r_[(target-y)[sel]*priority, np.zeros(len(names))]
        travel = np.linalg.lstsq(a, b, rcond=None)[0]
        for k, correction in CORNERS.get(slug, {}).items():
            travel[CONTROLS.index(k)] += correction
        travel[abs(travel) < .1] = 0
        return travel


def fit(arm, slug):
    if arm.get("socket_fit"):
        return
    skin = Skin(arm)
    offsets = sum(Socket(skin, side).delta for side in "LR")
    if slug == "tamamo-cross":
        # Both outer sclera tips share the moving upper lid. Fit them
        # underneath its stroke so the corner remains covered at closure.
        for side in "LR":
            white = Socket(skin, side).white
            tip = white[np.argmax(np.abs(skin.xyz[white, 0]))]
            for ob, mapping in skin.parts:
                for local, index in mapping.items():
                    if index == tip:
                        ob.data.vertices[local].co += ob.matrix_world.to_3x3().inverted() @ Vector((0, 0, .0036))
    skin.fit(offsets)
    skin.xyz[:, 2] += offsets
    fit_fringe(arm, shell(skin.xyz, slug))
    arm["socket_fit"] = True


def vector(values, digits=5):
    return f"Vector{len(values)}(" + ", ".join(str(round(float(n), digits)) for n in values) + ")"


def bake(destination):
    lines = resource_header("face_profiles") + ["LIDS = " + json.dumps(CONTROLS), "", "FIT = {"]
    root = Path(__file__).resolve().parents[3]
    slugs = set()
    for base in (root.parent / "umamu-characters", root):
        for path in (base / "art/characters").glob("*.glb"):
            with path.open("rb") as src:
                if src.read(4) == b"glTF":
                    slugs.add(path.stem)
    if not slugs:
        raise FileNotFoundError("Install at least one character GLB")
    if destination.resolve() == OUTPUT and OUTPUT.is_file():
        # A single-character install should never replace the roster.
        missing = set(re.findall(r'^\s*"([^"]+)": \[', OUTPUT.read_text(), re.MULTILINE)) - slugs
        if missing:
            raise ValueError("Use --export for a subset. Missing " + ", ".join(sorted(missing)))
    hair = ["", "FRINGE = {"]
    for slug in sorted(slugs):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        arm = import_rig(bpy.context.scene, slug)
        skin = Skin(arm)
        lines.append('\t"' + slug + '": [')
        for side in "LR":
            socket = Socket(skin, side)
            close = socket.close(skin, slug)
            lines.append("\t\t[" + ", ".join((vector(socket.tangent, 7), vector((socket.front, socket.back)),
                         vector(socket.bounds), vector(socket.seed), str(len(socket.white)))) + ",")
            lines.append("\t\t\t[" + ", ".join(str(round(float(v), 4)) for v in close) + "]],")
        lines.append("\t],")
        skin.xyz[:, 2] += sum(Socket(skin, side).delta for side in "LR")
        limits = shell(skin.xyz, slug).astype(int)
        hair.append('\t"' + slug + '": [')
        for row in limits:
            hair.append("\t\t" + ", ".join(map(str, row)) + ",")
        hair.append("\t],")
    destination.write_text("\n".join(lines + ["}"] + hair + ["}", ""]))
    print("Fitted", len(slugs), "rigs", destination)


if __name__ == "__main__":
    if not bpy.app.background:
        raise RuntimeError("Use a separate Blender background instance")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--export", type=Path, default=OUTPUT)
    options = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    bake(options.export)
