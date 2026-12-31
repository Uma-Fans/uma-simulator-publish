"""Sample deformed vertices against the basin, tile and lane-line envelopes."""
import argparse
import csv
import sys
from math import cos, sin
from pathlib import Path

import bpy
import numpy as np
from mathutils import Quaternion

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "motion"))
from activity_rig import Rig, Samples

# Pool-local dimensions from pool_hall in tools/tracen/sports/pool.py.
CENTER = np.array([144., 0., -57.])
BASIS = np.array([[1., 0., 0.], [0., 0., 1.], [0., -1., 0.]])
WATER = 1.535
TILES = .18
# Use the raised collar around every float as a continuous envelope.
RADIUS = .063
DIVES = {"dive", "plunge", "ladder", "north", "offset", "block", "corner", "rail", "arch",
         "outward", "along", "slant", "returning"}
ENTRIES = DIVES | {"splash", "runin", "channel", "crosslane", "oblique"}


def starting_block_gap(x, y, z):
    """Resolve the open space below the top during a running approach.

    Solid footprints from pool_hall. The local Y and Z coordinates here
    are height and minus Blender Y. The hand bar includes rounded ends.
    """
    dx = x - np.clip(np.floor(x / 2.5) * 2.5 + 1.25, -6.25, 6.25)
    gap = np.hypot(np.maximum(abs(dx) - .226, 0.), np.hypot(y - 1.756, z - 12.671)) - .024
    # Centre height and depth, full dimensions in game axes, pitch.
    for h, d, width, height, depth, a in (
            (1.739, 12.950, .460, .129, .480, 0.),
            (1.931, 12.830, .270, .417, .246, -.34),
            (2.169, 12.661, .669, .126, .623, -.13),
            (2.235, 12.660, .593, .023, .571, -.13)):
        dy = (y - h) * cos(a) + (z - d) * sin(a)
        dz = (z - d) * cos(a) - (y - h) * sin(a)
        surface = np.maximum(abs(dx) - width/2, np.maximum(abs(dy) - height/2, abs(dz) - depth/2))
        gap = np.minimum(gap, surface)
    return gap.min()


def ladder_gap(x, y, z):
    """Distance to the paired steel uprights and bent rails near each end."""
    a, b = np.abs(x), np.abs(z)
    near = (a > 6.9) & (np.abs(b - 11.16) < .72)
    if not near.any():
        return np.inf
    a, b, y = a[near], b[near], y[near]
    side = np.abs(b - 11.16) - .343
    vertical = np.maximum(y - 2.167, 0.)
    outer = (a-7.85)**2 + np.maximum(1.717-y, vertical)**2
    inner = (a-7.29)**2 + np.maximum(.317-y, vertical)**2
    arch = np.where(y >= 2.167, (np.hypot(a - 7.57, y - 2.167) - .28)**2, np.inf)
    # 39 mm tube, plus the maximum sagitta of the 12 chords.
    return np.sqrt(side**2 + np.minimum(arch, np.minimum(outer, inner))).min() - .0414


def clearance(s, table, selected):
    rig = Rig(s)
    meshes = [(obj, np.empty((len(obj.data.vertices), 3), dtype=np.float32))
              for obj in bpy.context.scene.objects if obj.type == 'MESH' and obj.visible_get()]
    deps = bpy.context.evaluated_depsgraph_get()
    bad = 0
    count = 0
    for key, block in s.clips.items():
        running = key.startswith(("coping_", "graze_", "halt_"))
        if selected is not None:
            if key not in selected:
                continue
        elif key not in ENTRIES and not running:
            continue
        for t in range(block["length"]):
            index = block["start"] + t
            rig.apply(index)
            row = s.meta[index]
            root = row["root"]
            position = np.array(root[:3]) - CENTER
            rotation = np.array(Quaternion(root[3:]).to_matrix()) @ BASIS
            best = np.full(5, np.inf)
            for obj, buffer in meshes:
                obj.evaluated_get(deps).data.vertices.foreach_get("co", buffer.ravel())
                mat = np.asarray(obj.matrix_world)
                points = buffer @ (rotation @ mat[:3, :3]).T + rotation @ mat[:3, 3] + position
                x, y, z = points.T
                if not len(y):
                    continue
                # Active stance contact on the dry deck is expected. Check
                # separation once the trailing foot has begun to clear it.
                edge = np.minimum(7.47 - np.abs(x), 12.485 - np.abs(z))
                if key not in DIVES or t >= 36 + row.get("approach", 0):
                    # The raised cap occupies a 0.48 m strip. The deck
                    # beyond it sits 72 mm lower, under the runner's feet.
                    cap = np.maximum(edge, -edge - .48)
                    best[0] = min(best[0], np.maximum(cap, y - 1.733).min())
                best[1] = min(best[1], y.min() - TILES)
                lane = x - np.clip(np.rint(x / 2.5), -2., 2.) * 2.5
                rope = np.sqrt(lane*lane + (y - 1.536)**2 + np.maximum(np.abs(z) - 12.5, 0.)**2)
                best[2] = min(best[2], rope.min() - RADIUS)
                if abs(position[0]) > 5. and abs(position[2]) > 8.:
                    best[3] = min(best[3], ladder_gap(x, y, z))
                if position[2] > 10. and (key != "block" or t >= 36):
                    # Initial foot contact on the sloping board is checked
                    # against its top plane by the Godot contact probes.
                    # Enclose the sloped board, post, footplate and bar at
                    # the block end in one conservative box per lane.
                    px = x - np.clip(np.floor(x/2.5)*2.5 + 1.25, -6.25, 6.25)
                    gap = np.maximum(abs(px)-.335, np.maximum(abs(z-12.748)-.444, y-2.284))
                    distance = gap.min()
                    if running and distance < .025:
                        # The box spans empty air under the platform. Resolve
                        # both overlap and grazing clearance against each solid
                        # when within 25 mm, including just outside the box.
                        distance = starting_block_gap(x, y, z)
                    best[4] = min(best[4], distance)
            assert np.isfinite(best[1:3]).all()
            bad += int(np.any(best < 0.))
            count += 1
            table.writerow([s.slug, key, t, *[round(v*1000, 4) if np.isfinite(v) else "" for v in best]])
    return count, bad


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--csv", type=Path, required=True)
    parser.add_argument("--rigs", type=lambda names: names.split(","))
    parser.add_argument("--clips", type=lambda names: names.split(","))
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    total = failed = 0
    with args.csv.open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(["rig", "clip", "tick", "rim_mm", "bottom_mm", "rope_mm", "ladder_mm", "block_mm"])
        for path in sorted(args.folder.glob("*.json")):
            if args.rigs and path.stem not in args.rigs:
                continue
            n, bad = clearance(Samples(path), writer, args.clips)
            total += n
            failed += bad
            print(path.stem, n, bad, flush=True)
    print(f"Entry poses {total}, poses crossing a boundary {failed}")
    if not total or failed:
        raise RuntimeError("Review water-entry measurements")


if __name__ == "__main__":
    if not bpy.app.background:
        raise RuntimeError("Use a background Blender instance")
    main()
