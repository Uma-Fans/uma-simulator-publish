"""Blender intersection check on final Godot poses."""
import json
import sys
from pathlib import Path

import bpy
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "motion"))
from bake_motion import LAST, PACES, import_rig


def surfaces(mesh):
    """Only compare triangles belonging entirely to one surface.

    Mixed faces at a stitched seam are deliberately excluded. The largest
    skinned mesh in the roster GLBs holds the body and the fitted clothes.
    """
    dominant = []
    for vertex in mesh.data.vertices:
        group = max(vertex.groups, key=lambda g: g.weight, default=None)
        dominant.append(mesh.vertex_groups[group.group].name if group else "")

    def triangles(prefixes):
        return [tuple(face.vertices) for face in mesh.data.polygons
                if all(dominant[v].startswith(prefixes) for v in face.vertices)]

    skirt = triangles(("Sp_Hi_MSkirt", "Sp_Wa_MSkirt"))
    legs = triangles(("Thigh", "Knee"))
    hands = triangles(("Elbow", "Wrist", "Index", "Middle", "Ring", "Pinky", "Thumb"))
    return skirt, legs, hands


def check(data):
    if not data.get("fitted"):
        raise ValueError("Use sample_stride.gd -- --roster to include the final bone edits")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    arm = import_rig(scene, data["slug"])
    mesh = max((o for o in scene.objects if o.type == 'MESH'), key=lambda o: len(o.data.vertices))
    skirt, legs, hands = surfaces(mesh)
    if not skirt or not legs or not hands:
        print("Skipping", data["slug"], "no comparable surfaces", len(skirt), len(legs), len(hands))
        return None

    hip = arm.pose.bones["Hip"]
    to_local = (arm.matrix_world @ hip.bone.matrix_local).to_3x3().inverted()
    axes = {}
    for name in data["clips"][PACES[0]][0]["turns"]:
        bone = arm.pose.bones[name]
        bone.rotation_mode = 'QUATERNION'
        axes[name] = (arm.matrix_world @ bone.bone.matrix_local).to_quaternion()
    panels = {name: (arm.matrix_world @ arm.pose.bones[name].bone.matrix_local).to_3x3().inverted()
              for rows in data["clips"].values() for row in rows for name in row.get("cloth", {})}
    gathered = {name for rows in data["clips"].values() for row in rows for name in row.get("gathers", {})}
    hits = 0
    if not set(PACES).issubset(data["clips"]):
        raise ValueError("Incomplete authored stride set")
    for speed, rows in data["clips"].items():
        if len(rows) != LAST + 1:
            raise ValueError(f"Unexpected number of poses for {speed} m/s")
        for i, row in enumerate(rows[:-1]):  # Skip the duplicate loop endpoint.
            hip.location = to_local @ Vector(row["shift"])
            for name, to_panel in panels.items():
                arm.pose.bones[name].location = to_panel @ Vector(row.get("cloth", {}).get(name, (0, 0, 0)))
            for name in gathered:
                arm.pose.bones[name].scale = (row.get("gathers", {}).get(name, 1.),) * 3
            for name, rest in axes.items():
                q = Quaternion(row["turns"][name])
                arm.pose.bones[name].rotation_quaternion = rest.inverted() @ q @ rest
            bpy.context.view_layer.update()
            skin = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
            points = [v.co.copy() for v in skin.data.vertices]
            hem = BVHTree.FromPolygons(points, skirt, all_triangles=True)
            leg_hits = hem.overlap(BVHTree.FromPolygons(points, legs, all_triangles=True))
            hand_hits = hem.overlap(BVHTree.FromPolygons(points, hands, all_triangles=True))
            if leg_hits or hand_hits:
                print(data["slug"], speed, "frame", i, "leg pairs", len(leg_hits), "arm pairs", len(hand_hits))
                hits += 1
    return hits, LAST * len(data['clips'])


if __name__ == "__main__":
    if not bpy.app.background or "--" not in sys.argv:
        raise RuntimeError("Run Blender in background mode and specify -- pose_directory")
    results = [check(json.loads(file.read_text())) for file in sorted(Path(sys.argv[-1]).glob("*.json"))]
    counts = [row[0] for row in results if row is not None]
    poses = sum(row[1] for row in results if row is not None)
    print(f"Checked {len(counts)} of {len(results)} rigs, {poses} poses, "
          f"{sum(counts)} poses with intersections")
    if not counts or sum(counts):
        raise RuntimeError("Review the pose export and reported frames")
