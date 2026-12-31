"""Blender checks on the skinned head, including importer and pose parity."""
import argparse
import csv
import itertools
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "motion"))
from activity_rig import Rig, Samples
from face_fit import Skin, Socket
from fringe_fit import moving_hair


def nearest(src, dst):
    tree = KDTree(len(dst))
    for i, v in enumerate(dst):
        tree.insert(v, i)
    tree.balance()
    return max(tree.find(v)[2] for v in src)


def bind_error(path, arm):
    other = path.with_suffix(".bind")
    if not other.exists():
        return None
    godot = np.fromfile(other, dtype="<f4").reshape(-1, 3)
    origin = arm.matrix_world @ arm.data.bones["Head"].head_local
    points = []
    for ob in bpy.context.scene.objects:
        if ob.type != 'MESH':
            continue
        slots = {i for i, mat in enumerate(ob.data.materials)
                 if any(key in mat.name for key in ("_face", "_eye", "_hair"))}
        if slots:
            ids = {i for p in ob.data.polygons if p.material_index in slots for i in p.vertices}
            points.extend(ob.matrix_world @ ob.data.vertices[i].co - origin for i in ids)
    blender = np.asarray(points)[:, (0, 2, 1)] * (1000, 1000, -1000)
    return max(nearest(godot, blender), nearest(blender, godot))


def bvh(points, triangles):
    return BVHTree.FromPolygons(points, triangles, all_triangles=True)


def exposed(skin, white, eye, cy):
    """Cast through both closed eyes from straight on and either side."""
    hits = 0
    for slope in (0., .66, -.66):
        direction = Vector((-slope, 0, -1))
        for side in (-1, 1):
            for a in np.arange(10, 79, .45):
                for b in np.arange(cy - 20, cy + 15, .45):
                    origin = (side*a + 45*slope, b, 130)
                    cover = skin.ray_cast(origin, direction)[3]
                    for surface in (white, eye):
                        hit = surface.ray_cast(origin, direction)[3]
                        if hit is not None and (cover is None or hit < cover):
                            hits += 1
    return hits


class Head:
    def __init__(self, arm):
        self.arm = arm
        self.head = arm.pose.bones["Head"]
        skin = Skin(arm)
        parts = {ob: dict(mapping) for ob, mapping in skin.parts}
        count = len(skin.xyz)
        white = np.concatenate([Socket(skin, side).white for side in "LR"])
        rows = np.isin(skin.faces[:, 0], white)
        self.white = skin.faces[rows].tolist()
        self.iris = skin.faces[skin.iris].tolist()
        self.cover = skin.faces[~rows & ~skin.iris].tolist()
        self.cy = skin.xyz[white, 1].mean()
        # A separate rigid hair cap is attached through the scalp. Test
        # every triangle with moving hair influences against the face.
        centre = skin.xyz[skin.faces].mean(axis=1)
        self.front = skin.faces[(centre[:, 2] > 9) & (centre[:, 1] < 157) & (centre[:, 1] > -62)].tolist()
        hair = []
        for ob, faces in moving_hair():
            mapping = parts.setdefault(ob, {})
            for j in np.unique(faces):
                if j not in mapping:
                    mapping[j] = count
                    count += 1
            hair.extend([[mapping[j] for j in f] for f in faces])
        self.hair = hair
        # Test duplicated UV islands at the lip seam. Distinct upper
        # and lower edges that meet at rest must remain free to part.
        groups = {}
        for i, name in enumerate(skin.dominant):
            if name.startswith("Mouth"):
                key = (name, *np.round(skin.xyz[i], 3))
                groups.setdefault(key, []).append(i)
        self.pairs = np.array([pair for ids in groups.values() for pair in itertools.combinations(ids, 2)])
        if not len(self.pairs):
            raise ValueError("No lip seam sampled")
        brows = []
        for ob in bpy.context.scene.objects:
            if ob.type != 'MESH':
                continue
            groups = {g.index for g in ob.vertex_groups if g.name.startswith("Eyebrow")}
            if not groups:
                continue
            vertices = {v.index for v in ob.data.vertices
                        if sum(g.weight for g in v.groups if g.group in groups) > .98}
            mapping = parts.setdefault(ob, {})
            for edge in ob.data.edges:
                a, b = edge.vertices
                if a in vertices and b in vertices:
                    for j in (a, b):
                        if j not in mapping:
                            mapping[j] = count
                            count += 1
                    brows.append((mapping[a], mapping[b]))
        self.parts = [(ob, np.asarray(list(mapping)), np.asarray(list(mapping.values())),
                       np.empty((len(ob.data.vertices), 3), 'f')) for ob, mapping in parts.items() if mapping]
        self.coords = np.zeros((count, 3))
        for ob, ix, dest, points in self.parts:
            ob.data.vertices.foreach_get("co", points.ravel())
            self.coords[dest] = (points[ix] @ np.array(ob.matrix_world.to_3x3()).T) * 1000
        edges = np.unique(np.array([(a, b) for a, b in brows]), axis=0)
        rest = np.linalg.norm(self.coords[edges[:, 0]] - self.coords[edges[:, 1]], axis=1)
        self.edges = edges[rest > 2]
        self.length = rest[rest > 2]
        if not len(self.edges):
            raise ValueError("No brow surface sampled")

    def sample(self):
        graph = bpy.context.evaluated_depsgraph_get()
        frame = self.arm.matrix_world @ self.head.matrix
        bind = self.arm.matrix_world @ self.head.bone.matrix_local
        axes = bind.to_3x3() @ frame.to_3x3().inverted()
        for ob, ix, dest, points in self.parts:
            mesh = ob.evaluated_get(graph)
            mesh.data.vertices.foreach_get("co", points.ravel())
            rot = np.array(axes @ mesh.matrix_world.to_3x3())
            origin = np.array(axes @ (mesh.matrix_world.translation - frame.translation))
            self.coords[dest] = ((points[ix] @ rot.T + origin)[:, (0, 2, 1)] * (1000, 1000, -1000))

    def check(self, rays):
        xyz = self.coords
        seam = np.linalg.norm(xyz[self.pairs[:, 0]] - xyz[self.pairs[:, 1]], axis=1).max()
        brow = np.linalg.norm(xyz[self.edges[:, 0]] - xyz[self.edges[:, 1]], axis=1)
        strain = abs(brow / self.length - 1).max()
        points = xyz.tolist()
        eye = bvh(points, self.iris)
        skin = bvh(points, self.cover)
        white = bvh(points, self.white)
        hits = len(eye.overlap(skin)) + len(eye.overlap(white))
        fringe = len(bvh(points, self.front).overlap(bvh(points, self.hair))) if self.hair else 0
        holes = exposed(skin, white, eye, self.cy) if rays else 0
        return hits, fringe, seam, strain, holes


def closures(meta, clip):
    """Sample one actual closed pose per blink, hold or sleep interval."""
    start = clip["start"]
    begin = None
    for t in range(clip["length"] + 1):
        if t < clip["length"] and min(meta[start + t]["lids"]) >= .99999:
            if begin is None:
                begin = t
        elif begin is not None:
            yield (begin + t - 1) // 2
            begin = None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("--csv", type=Path, required=True)
    parser.add_argument("--rigs", type=lambda s: s.split(","))
    parser.add_argument("--clips", type=lambda s: s.split(","))
    parser.add_argument("--step", type=int, default=1)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--rays", action="store_true", help="Also ray-test the closed portrait")
    mode.add_argument("--closures-only", action="store_true",
                      help="Ray-test the middle of every interval with both eyes fully closed")
    mode.add_argument("--bind-only", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    failed = total = 0
    with args.csv.open("w", newline="") as file:
        writer = csv.writer(file)
        writer.writerow(("rig", "clip", "tick", "iris", "fringe", "seam_mm", "brow_strain", "exposed", "bind_mm", "pose_mm"))
        for path in sorted(args.source.glob("*.json")):
            if args.rigs and path.stem not in args.rigs:
                continue
            s = Samples(path)
            if not s.facial:
                raise ValueError("Export with --verify and without --cloth-only")
            rig = Rig(s)
            delta = bind_error(path, rig.arm)
            if delta is not None:
                print("Rest", path.stem, delta, flush=True)
                failed += delta > .01
            if args.bind_only:
                if delta is None:
                    raise ValueError("Missing Godot bind points")
                writer.writerow((s.slug, "bind", 0, "", "", "", "", "", delta, ""))
                total += 1
                continue
            head = Head(rig.arm)
            for name, clip in s.clips.items():
                if args.clips and name not in args.clips:
                    continue
                ticks = closures(s.meta, clip) if args.closures_only else range(0, clip["length"], args.step)
                for tick in ticks:
                    f = clip["start"] + tick
                    rig.apply(f)
                    head.sample()
                    cast = args.closures_only or (args.rays and name == "portrait" and tick == 50)
                    hits, fringe, seam, strain, holes = head.check(cast)
                    error = float(rig.error(f).max())*1000
                    writer.writerow((s.slug, name, tick, hits, fringe, round(seam, 6), round(strain, 6),
                                     holes if cast else "", delta, round(error, 6)))
                    total += 1
                    failed += bool(hits or fringe or holes or seam > .01 or strain > .20 or error > .01)
            file.flush()
    print("Head", total, "checks", failed, "failures")
    if failed or not total:
        raise RuntimeError("Inspect the head checks")


if __name__ == "__main__":
    if not bpy.app.background:
        raise RuntimeError("Use a separate background Blender instance")
    main()
