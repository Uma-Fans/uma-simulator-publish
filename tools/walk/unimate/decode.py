"""将本机 UniMate 动作解码为特雷森模拟器所需的模型轴关节偏移量。"""
import argparse
import json
import sys
from hashlib import sha256
from pathlib import Path

import numpy as np

UNIMATE = Path(__file__).resolve().parents[3] / "design/unimate"
FPS = 30
sys.path.insert(0, str(UNIMATE / "upstream"))
from Animation import positions_global
from data_process.utils.asset_files import (
    FRAME_DIGEST_KEY,
    cond_frame_digest,
    glb_node_extra,
)
from unimate.utils.motion_utils import recover_unimate_anim_from_rot


def decode(take: Path, rig: Path):
    manifest = json.loads((take.parent.parent / "manifest.json").read_text())
    sample = manifest["samples"][take.name]
    if sha256(take.read_bytes()).hexdigest() != sample["sha256"]:
        raise ValueError(f"Invalid motion digest for {take}.")

    # cond.npy is a trusted local rig_preprocess dictionary, never a motion input.
    (asset, condition), = np.load(rig / "cond.npy", allow_pickle=True).item().items()
    digest = cond_frame_digest(condition)
    names = list(condition["joint_names"])
    if (not digest or digest != sample["frame_digest"] or sample["asset"] != asset
            or glb_node_extra(rig / f"{asset}.glb", FRAME_DIGEST_KEY) != digest
            or names != manifest["assets"][asset]["joint_names"]):
        raise ValueError(f"{rig} does not match the skeleton used for {take.name}.")
    features = np.load(take, allow_pickle=False)
    if (features.shape != (60, 24, 12) or not np.isfinite(features).all()
            or len(set(names)) != 24 or names[0] != "Hip"):
        raise ValueError("Expected a finite 60-frame, 24-joint body motion rooted at Hip.")

    # UniMate's decoder restores parent channels and returns T-pose offsets
    # in the same +Z forward frame as gait.gd. No Blender bone rolls remain.
    anim = recover_unimate_anim_from_rot(features, condition["parents"], condition["tpos_offsets"])
    rotations = anim.rotations.qs[:, :, [1, 2, 3, 0]]  # wxyz -> Godot xyzw
    if not np.allclose(np.linalg.norm(rotations, axis=-1), 1.0, atol=1e-5):
        raise ValueError("Invalid joint rotation.")
    rest = condition["tpos_first_frame"]
    span = float(rest[names.index("Head"), 1] - rest[names.index("Ankle_L"), 1])
    if span <= 0.0:
        raise ValueError("The prepared rig must be upright.")
    clip = {
        "fps": FPS, "names": names, "span": span,
        "rotations": rotations.round(7).tolist(),
        "hip": (anim.positions[:, 0] - rest[0]).round(7).tolist(),
        "source_sha256": sample["sha256"],
    }
    return clip, positions_global(anim)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("take", type=Path, help="A batch/motions/*.npy from sample.py.")
    parser.add_argument("--rig", type=Path, default=UNIMATE / "rig")
    parser.add_argument("--out", type=Path, help="Write a new clip JSON after reviewing the landmarks.")
    parser.add_argument("--span", type=float, help="Preview head-to-ankle span in metres.")
    args = parser.parse_args()
    clip, joints = decode(args.take, args.rig)
    if args.span is not None:
        if not 0.0 < args.span < float("inf"):
            parser.error("--span must be positive and finite.")
        joints *= args.span / clip["span"]
    print("frame,t_s," + ",".join(f"{name}_{axis}_m" for name in clip["names"] for axis in "xyz"))
    for index, frame in enumerate(joints):
        print(f"{index},{index / FPS:.5f}," + ",".join(f"{x:.5f}" for x in frame.flat))
    if args.out:
        data = json.dumps(clip, allow_nan=False, separators=(",", ":"))
        args.out.parent.mkdir(parents=True, exist_ok=True)
        with args.out.open("x") as file:
            file.write(data + "\n")


if __name__ == "__main__":
    main()
