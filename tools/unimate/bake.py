"""将 UniMate 推理输出的 24 关节特征数组烘焙为带溯源信息的动画 GLB。"""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import sys

import numpy as np

from motion_inputs import BODY_JOINTS, verify_motion

TOOLS_DIR = Path(__file__).resolve().parent
REPO_ROOT = TOOLS_DIR.parents[1]
UNIMATE_DIR = REPO_ROOT / "design" / "unimate"
sys.path.insert(0, str(UNIMATE_DIR / "upstream"))

from data_process.mesh_animation.animate_motion import animate_character
from data_process.mesh_animation import common as animation
from data_process.utils import blender_rig
from data_process.utils.asset_files import FRAME_DIGEST_KEY, cond_frame_digest, glb_node_extra


def bind_layered_action(armature, action):
    """兼容 Blender 5.0+ 分层 Action API：为骨骼对象创建 Slot 与通道包。"""
    slot = action.slots.new("OBJECT", armature.name)
    armature.animation_data_create()
    armature.animation_data.action = action
    armature.animation_data.action_slot = slot
    action.layers.new("Motion").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)


def add_layered_curves(action, bone_name, attribute, components, keyframes):
    """向上游动画导出管线提供线性插值的分层 F-Curve 写入实现。"""
    strip = action.layers[0].strips[0]
    channelbag = strip.channelbag(action.slots[0])
    path = f'pose.bones["{bone_name}"].{attribute}'
    for component in range(components):
        curve = channelbag.fcurves.new(data_path=path, index=component)
        curve.keyframe_points.add(len(keyframes))
        for point, (frame, value) in zip(curve.keyframe_points, keyframes):
            point.co = frame, value[component]
            point.interpolation = "LINEAR"
        curve.update()


blender_rig.bind_action = bind_layered_action
blender_rig._add_fcurves = add_layered_curves
export_original = blender_rig.export_animated_character
animation.export_animated_character = lambda path, formats: export_original(path, formats=("glb",))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--candidates", type=Path, required=True, help="generate.py 产出的候选动作目录。")
    parser.add_argument("--rig", type=Path, required=True, help="对应的规范化 24 关节骨架目录（含 cond.npy 与 GLB）。")
    args = parser.parse_args()

    rig = args.rig.resolve()
    candidates = args.candidates.resolve()
    condition = rig / "cond.npy"
    (asset, conditioning), = np.load(condition, allow_pickle=True).item().items()
    model = rig / f"{asset}.glb"
    frame_digest = cond_frame_digest(conditioning)
    if not frame_digest or glb_node_extra(model, FRAME_DIGEST_KEY) != frame_digest:
        raise ValueError(f"{model} does not match {condition}.")

    output = candidates / "baked"
    filenames = json.loads((candidates / "manifest.json").read_text())["samples"]
    manifest = json.loads((candidates / "manifest.json").read_text())
    provenance = {}
    for name in sorted(filenames):
        sample = manifest["samples"][name]
        if sample["frame_digest"] != frame_digest:
            raise ValueError(f"{name} was generated on a different skeleton.")
        clip = candidates / "motions" / name
        digest = verify_motion(clip)
        if digest != sample.get("sha256"):
            raise ValueError(f"{clip} does not match its fresh inference manifest.")
        reference_noise = sample.get("reference_noise")
        provenance[f"candidates/{clip.stem}"] = {
            "frame_digest": frame_digest,
            "joint_count": len(BODY_JOINTS),
            "motion_sha256": digest,
            "seed": reference_noise["seed"] if reference_noise else manifest["runs"][sample["run"]]["seed"],
            "regenerated": True,
        }

    for name in sorted(filenames):
        clip = candidates / "motions" / name
        animate_character(str(model), str(clip), str(condition), str(output),
                          "general", extra_bones_strategy="keep")
        baked = output / f"{clip.stem}.glb"
        provenance[f"candidates/{clip.stem}"]["baked_sha256"] = sha256(baked.read_bytes()).hexdigest()

    (output / "provenance.json").write_text(json.dumps(provenance, indent=2) + "\n")


if __name__ == "__main__":
    main()
