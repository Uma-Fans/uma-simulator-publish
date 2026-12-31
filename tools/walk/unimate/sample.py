"""Generate offline motion candidates on a prepared 24-joint UniMate rig."""
import argparse
import json
import os
import sys
from functools import partial
from hashlib import sha256
from pathlib import Path

UNIMATE = Path(__file__).resolve().parents[3] / "design/unimate"
MODEL = UNIMATE / "model"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("batch", type=Path, help="A new directory for the inference run.")
    parser.add_argument("prompt")
    parser.add_argument("--rig", type=Path, default=UNIMATE / "rig")
    parser.add_argument("--device", choices=("cpu", "mps", "auto"), default="auto")
    parser.add_argument("--seed", type=int, default=10)
    parser.add_argument("--takes", type=int, default=1)
    args = parser.parse_args()
    batch, rig = args.batch.resolve(), args.rig.resolve()
    if batch.exists() or args.takes < 1 or not args.prompt.strip():
        parser.error("Use a new batch directory, a positive take count and a nonempty prompt.")
    if not (rig / "cond.npy").is_file():
        parser.error(f"No prepared rig at {rig}.")

    # UniMate and the local text encoder read these settings during import.
    os.environ.update(HF_HUB_OFFLINE="1", HF_HUB_CACHE=str(UNIMATE / "hf-cache"),
                      PYTORCH_ENABLE_MPS_FALLBACK="1", MPLBACKEND="Agg")
    sys.path.insert(0, str(UNIMATE / "upstream"))
    import numpy as np
    import torch
    from data_process.utils.asset_files import (
        FRAME_DIGEST_KEY,
        cond_frame_digest,
        glb_node_extra,
    )
    from unimate.inference import sample

    (asset, condition), = np.load(rig / "cond.npy", allow_pickle=True).item().items()
    names = condition["joint_names"]
    digest = cond_frame_digest(condition)
    if (len(names) != 24 or names[0] != "Hip" or not digest
            or glb_node_extra(rig / f"{asset}.glb", FRAME_DIGEST_KEY) != digest):
        parser.error("Expected a matching 24-joint rig and canonical GLB.")

    device = args.device
    if device == "auto":
        device = "mps" if torch.backends.mps.is_available() else "cpu"
    if device == "mps":
        # torchdiffeq defaults to a float64 time grid, unsupported by Metal.
        from unimate.models.flow import integrators
        integrators.odeint = partial(integrators.odeint, options={"dtype": torch.float32})

    config = json.loads((MODEL / "config.json").read_text())
    config["dataset"]["max_joints"] = 24
    config["sampling"]["device"] = device
    settings = batch / "config"
    settings.mkdir(parents=True)
    (settings / "config.json").write_text(json.dumps(config, indent=2))
    (settings / "dataset_stats.npy").symlink_to(MODEL / "dataset_stats.npy")
    sample.main(sample.InferenceArgs(
        exp_dir=str(settings), model_path=str(MODEL / "checkpoints/checkpoint_step_150000.pt"),
        asset=(str(rig),), prompt=(args.prompt,), output_dir=str(batch),
        num_repetitions=args.takes, seed=args.seed, batch_size=1,
        cfg_scale=3.0, only_save_motion=True,
    ))
    manifest = batch / "manifest.json"
    data = json.loads(manifest.read_text())
    if len(data["samples"]) != args.takes:
        raise ValueError("UniMate did not produce the requested number of takes.")
    for name, entry in data["samples"].items():
        take = batch / "motions" / name
        entry["sha256"] = sha256(take.read_bytes()).hexdigest()
        print(take)
    manifest.write_text(json.dumps(data, indent=2) + "\n")


if __name__ == "__main__":
    main()
