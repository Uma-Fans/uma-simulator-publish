"""Validate and pool the per-frame measurements written by benchmark_walk.gd."""

import argparse
import json
import math
from pathlib import Path


def statistics(samples):
    frames = sorted(t for sample in samples for t in sample["frame_us"])
    elapsed = sum(sample["elapsed_us"] for sample in samples)
    n = len(frames)
    slow = frames[-math.ceil(n * 0.01) :]
    return {
        "fps": n * 1e6 / elapsed,
        "mean_ms": elapsed / (n * 1000),
        "p95_ms": frames[math.ceil(n * 0.95) - 1] / 1000,
        "low_1pct": len(slow) * 1e6 / sum(slow),
        "late": sum(t * 60 > 1_000_000 for t in frames),
        "count": n,
    }


def read_run(path):
    routes = json.loads(path.read_text())
    if not routes:
        raise ValueError(f"{path} contains no samples")
    for key, sample in routes.items():
        label = f"{path} / {key}"
        frames = sample["frame_us"]
        n = len(frames)
        if not frames or min(frames) <= 0 or sample["fence_us"] < 0:
            raise ValueError(f"{label} has an invalid frame interval")
        if sum(frames) + sample["fence_us"] != sample["elapsed_us"]:
            raise ValueError(f"{label} disagrees with its elapsed time")
        if not 0.95 * n <= sample["visible_frames"] <= n or not sample["distance_m"] > 0:
            raise ValueError(f"{label} lacks a visible, moving player")
        if key == "mirror" and not 0.95 * n <= sample["mirror_frames"] <= n:
            raise ValueError(f"{label} lacks an active mirror")
        measured = statistics([sample])
        for metric in ("fps", "mean_ms", "p95_ms", "low_1pct"):
            if not math.isclose(measured[metric], sample[metric]):
                raise ValueError(f"{label} disagrees with its {metric}")
    return routes


def configuration(sample):
    presented = sample["presented"]
    render_loop = sample.get("render_loop", presented)
    # Earlier benchmarks used a fixed 720p framebuffer and the afternoon sky.
    if not {"framebuffer", "render_percent", "start_hour"}.intersection(sample):
        return presented, render_loop, (1280, 720), 100, 14
    width, height = sample["framebuffer"]
    scale = sample["render_percent"]
    hour = sample["start_hour"]
    if min(width, height) < 2 or not 50 <= scale <= 100 or not 0 <= hour < 24:
        raise ValueError("Invalid framebuffer size, render scale or start hour")
    return presented, render_loop, (width, height), scale, hour


def pool(paths):
    runs = [read_run(path) for path in paths]
    if any(run.keys() != runs[0].keys() for run in runs):
        raise ValueError("Supply reports with the same routes")
    conditions = {
        (s.get("weather", "clear"), s.get("weather_phase", ""), s.get("quality", "high"))
        for run in runs for s in run.values()
    }
    if len(conditions) != 1:
        raise ValueError("Pool only runs with the same weather, phase and quality preset")
    modes = {configuration(s) for run in runs for s in run.values()}
    if len(modes) != 1:
        raise ValueError("Pooling requires matching presentation, render loop, framebuffer size, render scale and start hour")
    return modes.pop(), {key: statistics([run[key] for run in runs]) for key in runs[0]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("results", nargs="+", type=Path)
    parser.add_argument("--before", nargs="+", type=Path)
    args = parser.parse_args()
    mode, after = pool(args.results)
    before = None
    if args.before:
        old_mode, before = pool(args.before)
        if old_mode != mode:
            raise ValueError("Comparison requires matching presentation, render loop, framebuffer size, render scale and start hour")
        if before.keys() != after.keys():
            raise ValueError("Comparison requires the same routes in both builds")
    columns = "Before FPS | After FPS" if before else "FPS"
    print(f"| Route | {columns} | Mean ms | P95 ms | 1% low FPS | Over 16.67 ms |")
    print("| --- |" + " ---: |" * (6 if before else 5))
    for key, result in after.items():
        prefix = f" {before[key]['fps']:.1f} |" if before else ""
        print(
            f"| {key} |{prefix} {result['fps']:.1f} | {result['mean_ms']:.2f} | "
            f"{result['p95_ms']:.2f} | {result['low_1pct']:.1f} | "
            f"{result['late']} / {result['count']} |"
        )


if __name__ == "__main__":
    main()
