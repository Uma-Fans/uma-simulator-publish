"""Blender contact test for loose attachments on real gameplay transfers.

Use the same fully weighted triangle convention as check_stride_mesh. Include
attached tips of moving chains, but exclude the stitches joining them to skin.
"""
import argparse
import csv
import re
import sys
from collections import Counter
from functools import cache
from pathlib import Path

import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "motion"))
from activity_rig import Rig, Samples

PROPS = {"Cycle_FRAME", "Chair", "Bed", "Door"}
LOOSE = re.compile(r"Sp_(?:He_(Hair|Ear|Acc)|\w\w_(Ribbon|Robbon|Mantle|Jacket))")
ARM = ("Arm_", "Elbow", "Wrist", "Index", "Middle", "Thumb", "Ring", "Pinky")


TORSO = ("Neck", "Chest", "Spine", "Waist", "Hip")
BODY = TORSO + ARM + ("Thigh", "Knee", "Ankle", "Toe")
FAST = ("dash", "bank", "launch", "finish", "upstairs", "vault", "downstairs")


def attachments(arms, survey=False):
    target = BODY if survey else ARM if arms else ()
    names, meshes, triangles, body = [], [], [], []
    for ob in bpy.context.scene.objects:
        if ob.type != 'MESH' or not ob.vertex_groups:
            continue
        groups = [g.name for g in ob.vertex_groups]
        offset = len(names)
        for v in ob.data.vertices:
            group = max(v.groups, key=lambda g: g.weight, default=None)
            names.append(groups[group.group] if group else "")
        start = len(triangles) + len(body)
        for poly in ob.data.polygons:
            indices = tuple(offset+j for j in poly.vertices)
            if target and all(names[j].startswith(target) for j in indices):
                body.append(indices)
            elif arms and all(names[j].startswith(("Sp_Hi_MSkirt", "Sp_Wa_MSkirt")) for j in indices) or all(LOOSE.match(names[j]) and (not arms or not names[j].startswith(("Sp_Ao", "Sp_El")))
                     for j in indices):
                triangles.append(indices)
        if start != len(triangles) + len(body):
            work = np.empty((len(ob.data.vertices), 3), dtype=np.float32)
            meshes.append((ob, offset, np.asarray(ob.matrix_world), work))
    if not triangles:
        raise ValueError("No weighted attachment triangles")
    keep, remap = np.unique(np.ravel(triangles), return_inverse=True)
    if target and not body:
        raise ValueError("No weighted body triangles")
    body_points, body_faces = np.unique(np.ravel(body), return_inverse=True)
    return meshes, names, np.asarray(triangles), keep, remap.reshape(-1, 3).tolist(), body_points, body_faces.reshape(-1, 3)


def classify_surfaces(names, cloth, skin):
    # At mixed edges, use the majority label, breaking ties in mesh order.
    @cache
    def link(i):
        return Counter(names[j] for j in cloth[i]).most_common(1)[0][0]

    @cache
    def region(i):
        return Counter(names[j].split("_")[0] for j in skin[i]).most_common(1)[0][0]

    def survey(pairs):
        hits = Counter()
        for a, b in pairs:
            bone, limb = link(a), region(b)
            # Exclude torso attachments, ornaments sewn to a boot or wrist,
            # and ear trim. Shoulder seams can still register as contacts.
            if limb in TORSO or bone.startswith(("Sp_An", "Sp_Ao", "Sp_El", "Sp_Kn")):
                continue
            if any(k in bone for k in ("Hair", "Ribbon", "Robbon", "Mantle", "Jacket")):
                hits[bone, limb] += 1
        return hits

    return survey


def test(s, args, writer, totals):
    scan_body = args.arms or args.survey
    if not s.meta or not s.fitted or (not scan_body and not s.geometry):
        raise ValueError("Record final activities with --verify --props")
    if args.strict and args.clips and not set(args.clips).issubset(s.clips):
        raise ValueError(f"{s.slug} is missing a requested clip")
    rig = Rig(s)
    meshes, names, faces, keep, compact, body_points, body = attachments(args.arms, args.survey)
    if args.survey:
        classify = classify_surfaces(names, faces, body_points[body])
    xyz = np.zeros((len(names), 3))
    deps = bpy.context.evaluated_depsgraph_get()
    bad = 0
    for key, clip in s.clips.items():
        if args.clips and key not in args.clips:
            continue
        frames = set(range(0, clip["length"], args.step))
        if not args.survey:
            frames.add(clip["length"] - 1)
        for t in sorted(frames):
            frame = clip["start"] + t
            if args.stationary and s.meta[frame]["speed"] > .001:
                continue
            shapes = [] if scan_body else list(s.equipment(frame, PROPS))
            if not shapes and not scan_body:
                continue
            rig.apply(frame)
            for ob, start, matrix, points in meshes:
                ob.evaluated_get(deps).data.vertices.foreach_get("co", points.ravel())
                xyz[start:start+len(points)] = points @ matrix[:3, :3].T + matrix[:3, 3]
            if scan_body:
                shapes.append(("Limbs" if args.survey else "Arms", xyz[body_points], body))
            tree = BVHTree.FromPolygons(xyz[keep].tolist(), compact, all_triangles=True)
            for label, points, polys in shapes:
                shape = BVHTree.FromPolygons(points.tolist(), polys.tolist(), all_triangles=True)
                pairs = tree.overlap(shape)
                totals[label] += 1
                if args.survey:
                    hits = classify(pairs)
                    bad += bool(hits)
                    for (bone, limb), count in sorted(hits.items()):
                        writer.writerow([s.slug, key, t, limb, count, bone])
                    if not hits:
                        writer.writerow([s.slug, key, t, "", 0, ""])
                    continue
                worst = ""
                if pairs:
                    indices = np.unique(faces[[a for a, _ in pairs]])
                    worst = Counter(names[j] for j in indices).most_common(1)[0][0]
                    bad += 1
                writer.writerow([s.slug, key, t, label, len(pairs), worst])
    print(s.slug, len(faces), "triangles", bad, "contacts", flush=True)
    return bad


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    parser.add_argument("--csv", type=Path, required=True)
    parser.add_argument("--step", type=int, default=1)
    parser.add_argument("--clips", type=lambda value: value.split(","))
    parser.add_argument("--rigs", type=lambda value: value.split(","))
    parser.add_argument("--strict", action="store_true",
                        help="Require the full 60 Hz loose-fabric survey with no affected frames")
    parser.add_argument("--stationary", action="store_true",
                        help="Use with --arms for the stopped portion of the cooldown")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--survey", action="store_true",
                      help="Report loose fabric vs limbs on fast actions without gating on overlap")
    mode.add_argument("--arms", action="store_true",
                        help="Test clothing, ribbons, hair and skirt against both resting arms (defaults to idle)")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    if args.strict and (not args.survey or args.step != 1):
        parser.error("--strict requires --survey at every tick")
    if args.stationary and not args.arms:
        parser.error("--stationary requires --arms")
    if args.step < 1:
        parser.error("--step must be positive")
    if args.survey and not args.clips:
        args.clips = FAST
    if args.arms and not args.clips:
        args.clips = ["idle"]
    totals = Counter()
    failures = 0
    with args.csv.open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(["rig", "clip", "tick", "limb" if args.survey else "prop", "pairs", "bone"])
        for source in sorted(args.folder.glob("*.json")):
            if not args.rigs or source.stem in args.rigs:
                failures += test(Samples(source), args, writer, totals)
                stream.flush()
    print("Swept attachments", dict(totals), failures, "contacts")
    if not totals or (failures and (args.strict or not args.survey)):
        raise ValueError("Contact check failed or selected surfaces were missing")


if __name__ == "__main__":
    main()
