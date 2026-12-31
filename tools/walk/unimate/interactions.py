"""Generate and inspect interaction candidates on the local UniMate body rig."""
import argparse
import json
import subprocess
import sys
from pathlib import Path

from decode import UNIMATE, decode

PROMPTS = {
    "read": "A standing reader raises an open book in both hands, looks down at the pages and reads quietly.",
    "eat": "A person sits at a dining table, lifts a spoon of food to the mouth with the right hand and lowers it to the table.",
    "sit": "A person bends both knees and lowers onto a chair, resting their hands comfortably on their thighs.",
    "rest": "A person lies on their back on a bed with their head on a pillow and arms resting beside them, breathing slowly.",
    "swim": "A swimmer swims forward with a front crawl, face down, alternating overhead arm strokes and fluttering the feet.",
    "jump": "A person bends their knees and jumps up, swinging both arms forward, then lands softly on both feet.",
}


def inspect(batch, rig):
    import numpy as np

    # These are the five channels layered by Pastime. Compare them separately
    # from ankle or wrist spikes which the contact solver will replace.
    gesture = ("Spine", "Chest", "Neck", "Shoulder_L", "Shoulder_R")
    report = []
    for path in sorted((batch / "motions").glob("*.npy")):
        clip, joints = decode(path, rig)
        joints *= 1.218 / clip["span"]
        names = clip["names"]
        hip = joints[:, names.index("Hip")]
        hand = joints[:, names.index("Hand_Attach_R")]
        head = joints[:, names.index("Head")]
        near = np.linalg.norm(hand - head, axis=1)
        tracks = np.asarray(clip["rotations"])
        delta = np.abs((tracks[1:] * tracks[:-1]).sum(axis=2))
        upper = delta[:, [names.index(name) for name in gesture]]
        entry = {
            "file": path.name, "source_sha256": clip["source_sha256"],
            "hip_y_metres": [float(hip[:, 1].min()), float(hip[:, 1].max())],
            "root_drift_xz_metres": float(np.linalg.norm((hip[-1] - hip[0])[[0, 2]])),
            "head_minus_hip_frame_30_metres": (head[30] - hip[30]).tolist(),
            "gesture_max_degrees_per_frame": float(np.rad2deg(2 * np.arccos(np.clip(upper.min(), 0, 1)))),
            "closest_hand_head_frame": int(near.argmin()),
            "closest_hand_head_metres": float(near.min()),
            "max_rotation_degrees_per_frame": float(np.rad2deg(2 * np.arccos(np.clip(delta.min(), 0, 1)))),
        }
        report.append(entry)
        print(json.dumps(entry), flush=True)
    if not report:
        raise ValueError(f"No candidates in {batch}")
    (batch / "review.json").write_text(json.dumps(report, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--actions", nargs="+", choices=PROMPTS, default=list(PROMPTS))
    parser.add_argument("--rig", type=Path, default=UNIMATE / "rig")
    parser.add_argument("--takes", type=int, default=2)
    parser.add_argument("--review-only", action="store_true", help="Recheck existing files without running inference.")
    args = parser.parse_args()
    for action in args.actions:
        batch = args.folder / action
        if not args.review_only:
            subprocess.run([sys.executable, str(Path(__file__).with_name("sample.py")),
                            str(batch), PROMPTS[action], "--takes", str(args.takes),
                            "--rig", str(args.rig)], check=True)
        inspect(batch, args.rig)


if __name__ == "__main__":
    main()
