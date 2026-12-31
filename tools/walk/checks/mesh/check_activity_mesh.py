"""Blender BVH on the evaluated clothes and limbs of a gameplay recording."""
import argparse
import csv
import sys
from collections import Counter
from pathlib import Path

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "motion"))
from activity_rig import Rig, Samples

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_stride_mesh import surfaces


def check(samples, args, report, totals):
    if not samples.fitted or not samples.meta:
        raise ValueError("Record the final playback with --verify, without --base")
    rig = Rig(samples)
    mesh = max((o for o in bpy.context.scene.objects if o.type == 'MESH'), key=lambda o: len(o.data.vertices))
    skirt, legs, hands = surfaces(mesh)
    if not skirt or not legs or not hands:
        print("No separate weighted surfaces", samples.slug, len(skirt), len(legs), len(hands), flush=True)
        return False
    local = np.array(mesh.matrix_world.inverted())
    names = []
    for v in mesh.data.vertices:
        group = max(v.groups, key=lambda g: g.weight, default=None)
        names.append(mesh.vertex_groups[group.group].name if group else "")
    def joint(faces, overlaps, index):
        return Counter(names[v] for pair in overlaps for v in faces[pair[index]]).most_common(1)[0][0] if overlaps else ""
    # Compact only the triangle indices. The vertex positions still come
    # directly from Blender after armature evaluation at each physics tick.
    points = np.empty((len(names), 3), dtype=np.float32)
    active = np.unique(np.asarray(skirt + legs + hands))
    panels, lower, arms = (np.searchsorted(active, f).tolist() for f in (skirt, legs, hands))
    problems = {}
    for name, clip in samples.clips.items():
        if args.clips and name not in args.clips:
            continue
        frames = set(range(0, clip["length"], args.step))
        frames.add(clip["length"] - 1)
        if name == "kick":
            frames.add(32)
        hits = 0
        for i in sorted(frames):
            frame = clip["start"] + i
            rig.apply(frame)
            skin = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
            skin.data.vertices.foreach_get("co", points.ravel())
            coords = points[active].tolist()

            def tree(faces, vertices=coords):
                return BVHTree.FromPolygons(vertices, faces, all_triangles=True)

            hem = tree(panels)
            a = hem.overlap(tree(lower))
            b = hem.overlap(tree(arms))
            rigid = {}
            if samples.meta:
                for label, coords, tris in samples.equipment(frame, {"Cycle_FRAME", "Chair", "Bed", "Door"}):
                    model = coords @ local[:3, :3].T + local[:3, 3]
                    shape = BVHTree.FromPolygons(model.tolist(), tris.tolist(), all_triangles=True)
                    intersections = hem.overlap(shape)
                    rigid.setdefault(label, []).extend(intersections)
                    totals[label] += 1
                    if intersections:
                        totals[label+"_touch"] += 1
            prop = next((v for v in rigid.values() if v), [])
            hits += int(bool(a or b or prop))
            report.writerow([samples.slug, name, i, len(a), len(b), joint(skirt, a, 0), joint(legs, a, 1),
                             joint(skirt, b, 0), joint(hands, b, 1), len(prop), joint(skirt, prop, 0)])
        if hits:
            problems[name] = hits
        totals[name] += len(frames)
        totals['poses'] += len(frames)
        totals['hits'] += hits
    print(samples.slug, problems or "clear", flush=True)
    return True


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("samples", type=Path)
    p.add_argument("--csv", type=Path, required=True)
    p.add_argument("--step", type=int, default=1)
    p.add_argument("--rigs", type=lambda s: s.split(","))
    p.add_argument("--clips", type=lambda s: s.split(","))
    args = p.parse_args(sys.argv[sys.argv.index("--")+1:])
    totals = Counter()
    with args.csv.open("w", newline="") as file:
        report = csv.writer(file)
        report.writerow(["rig", "clip", "tick", "leg", "hand", "hem_leg", "limb", "hem_hand", "arm", "support", "hem_support"])
        for path in sorted(args.samples.glob("*.json")):
            if args.rigs and path.stem not in args.rigs:
                continue
            totals["rigs"] += int(check(Samples(path), args, report, totals))
            file.flush()
    print("BVH totals", dict(totals))
    if not totals["poses"] or totals["hits"]:
        raise RuntimeError("Inspect the reported overlaps and the recording directory")


if __name__ == "__main__":
    if not bpy.app.background:
        raise RuntimeError("Use a separate background Blender instance")
    main()
