"""Sample floors along representative routes in a saved, fully assembled campus.

Run with Blender in background mode. A downward ray starts 1.79 m above
the expected floor at each point, with extra rays on each side. This checks
for missing floors and obstacles in the model, not runtime character physics.
"""

import json
import math
import sys
from itertools import pairwise
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from queries.floor_queries import Floors

scene = bpy.context.scene
grid = Floors(bpy.context.evaluated_depsgraph_get())


failures = []
successes = []


def check(points, name, *, step=0.24):
    hits = []
    for point, next_point in pairwise(points):
        src = Vector(point)
        dst = Vector(next_point)
        path = dst - src
        intervals = math.ceil(path.length / step)
        for i in range(intervals + 1):
            p = src.lerp(dst, i / intervals)
            for off in [-0.24, 0, 0.24]:
                q = p + Vector((-path.y, path.x, 0)).normalized() * off
                obj, h = grid.below(q)
                if obj and abs(h - p.z) <= 0.25:
                    continue
                obstacle = obj.name if obj else "no floor"
                if not hits or hits[-1][-1] != obstacle:
                    hits.append((tuple(round(v, 2) for v in q), round(h, 3) if obj else None, obstacle))
    if hits:
        failures.append(f"{name} has {len(hits)} path interruptions. First hits {hits[:5]}")
        print(failures[-1], flush=True)
        return
    successes.append(name)
    print(name, "passed", flush=True)


def check_row_clearance():
    # Sweep through the full length of each bank, including the armrests.
    # The two staggered blocks are separated by a transverse aisle.
    for start, count in ((-33.932, 7), (-25.577, 3)):
        for row in range(1, count):
            x = start + row * 0.945 - 0.433
            check([(x, 148.6, 0.131), (x, 157.4, 0.131)], f"Lecture aisle {x:.3f}", step=0.04)
    sofas = [obj for obj in scene.objects if obj.name.startswith("Settee   /   chenille")]
    assert len(sofas) == 12
    for sofa in sofas:
        ends = [sofa.matrix_world @ Vector((x, -0.572, 0)) for x in (-1.26, 1.26)]
        check(ends, sofa.name, step=0.04)


check_row_clearance()


def check_thresholds():
    # A downward floor ray misses floating undersides that can stop a capsule.
    runners = [o for o in scene.objects if o.name.startswith("Inlaid runner   /   oak panels")]
    assert len(runners) == 6
    for runner in runners:
        side = 1 if runner.location.x > 0 else -1
        for y in (104.63, 110, 125.95, 136.61, 147.27):
            for x in (53.32, 53.41, 53.55, 53.79, 54.13):
                local = (side * (x - 55), y, -0.08)
                hit, p, _, _ = runner.ray_cast(local, (0, 0, 1), distance=0.1)
                if not hit or p.z > -0.001:
                    failures.append(f"{runner.name} floating finish at {local}, underside {p.z:.5f}")
                    break
            # Cover the reveal from the last decorative floor inlay (53.306)
            # to the uninterrupted gallery, across both faces of the partition.
            previous = None
            for i in range(30):
                x = side * (53.31 + 0.01 * i)
                obj, z = grid.below(Vector((x, y, runner.location.z)))
                if not obj or not 0.006 <= z - runner.location.z <= 0.017:
                    failures.append(f"{runner.name} incomplete threshold at {(x, y)}, Z {z:.5f}")
                    break
                if previous is not None and abs(previous - z) > 0.0021:
                    failures.append(f"{runner.name} threshold lip at {(x, y)}, Z {previous:.5f} to {z:.5f}")
                    break
                previous = z
    for side in (-1, 1):
        # Check both former stone risers at each end of a teaching link, and
        # the matching pair at the lodge end of each shorter approach.
        for x0, y0, gradient in (
            (37.25, 119.446, 4 / 8.835),
            (44.15, 122.57, 4 / 8.835),
            (44.15, 63.04, -1.27 / 31.19),
        ):
            previous = None
            for i in range(-50, 51):
                dx = i * 0.02
                x, y = side * (x0 + dx), y0 + dx * gradient
                obj, z = grid.below(Vector((x, y, 0.1)))
                if not obj or not 0.04 <= z <= 0.13 or previous is not None and abs(previous - z) > 0.003:
                    failures.append(f"Covered link at {(x, y)}, Z {previous} to {z:.5f}")
                    break
                previous = z
        for dx in (-0.72, 0, 0.72):
            for y in (83.76, 83.81, 83.86, 83.91, 83.96):
                x = side * 51 + dx
                obj, z = grid.below(Vector((x, y, 0.12)))
                if not obj or not 0.116 <= z <= 0.138:
                    failures.append(f"Dining threshold at {(x, y)} measures {z:.4f}")
    if not failures:
        print("30 wing thresholds, 2 stair parapets, 4 covered links and both north lodge entrances passed", flush=True)
    for issue in failures:
        print(issue, flush=True)


def check_return_walls():
    # Walking routes cannot detect a missing partition or a wall through a window.
    bays = [obj for obj in scene.objects if obj.name.startswith("Bay   /   3 floors")]
    shells = [obj for obj in scene.objects if obj.name.startswith("Return   /   teaching floors")]
    for side in (-1, 1):
        shell = next(obj for obj in shells if side * obj.bound_box[0][0] > 0)
        for y in (112.45, 114.247, 116.0):
            for h in (0.15, 0.59, 0.99):
                start = (side * 46.4, y, 9.22 + h)
                hit, p, _, _ = shell.ray_cast(start, (side, 0, 0), distance=0.95)
                if not hit or abs(abs(p.x) - 47.21) > 0.03:
                    failures.append(f"Third-floor stair parapet missing from {start}")
        ends = [(53.422 * side, 96), (53.422 * side, 150)]
        ends.extend((45 * side, y) for y in (106.84, 112.27, 128.16, 138.82))
        for k in range(3):
            z = 0.12 + 4.55 * k
            for x in (45.5, 46.4, 47.17):
                for h in (0.4, 1.5, 3.8):
                    # From the landing, the rear wall must reach the courtyard façade.
                    start = (side * x, 112.9, z + h)
                    hit, p, _, _ = shell.ray_cast(start, (0, -1, 0), distance=0.8)
                    assert hit and abs(p.y - 112.3035) < 0.005, ("Wash suite wall", start)
            for x, y in ends:
                point = Vector((x, y, z + 1.55))
                bay = min(bays, key=lambda obj: (obj.location - point).length_squared)
                local = bay.matrix_world.inverted() @ point
                # Probe the back of the masonry at both edges of the partition.
                # Glass lies in front of this 0.24–0.39 m interval.
                for dx in (-0.07, 0.07):
                    start = (local.x + dx, 0.24, local.z)
                    hit, _, _, _ = bay.ray_cast(start, (0, 1, 0), distance=0.15)
                    assert hit, ("Partition at window", point, bay.name, dx)
    print("Six wash suite walls and 36 partition ends passed", flush=True)


check_return_walls()
check_thresholds()
check(
    [
        (0, -4, 0.04),
        (0, 78, 0.04),
        (6.23, 83, 0.04),
        (6.23, 87, 0.04),
        (77, 87, 0.04),
        (77, 185, 0.04),
        (78, 189, 0.04),
        (78, 244, 0.052),
        (57, 244, 0.052),
    ],
    "Track",
)
check(
    [
        (78, 189, 0.04),
        (78, 191, 0.04),
        (7, 191, 0.04),
        (7, 194.1, 0.04),
        (7, 200.5, 3.2),
        (7, 205.17, 3.2),
        (-3.16, 205.17, 3.2),
        (-5.8, 205.17, 4.56),
        (-19, 204, 4.56),
    ],
    "Viewing deck",
)
check(
    [
        (0, 78, 0.04),
        (-6.22, 84, 0.04),
        (-6.22, 90, 0.04),
        (0, 98, 0.04),
        (0, 118.4, 0.12),
        (8.53, 118.4, 0.12),
        (8.53, 122.43, 0.12),
        (12, 122.43, 0.12),
    ],
    "Classroom",
)
check(
    [
        (0, 118, 0.12),
        (-1.4, 121.5, 0.12),
        (-1.4, 125.93, 2.395),
        (-1.4, 126.48, 2.395),
        (1.36, 126.48, 2.395),
        (1.36, 125.93, 2.395),
        (1.36, 121.5, 4.67),
        (1.36, 118.51, 4.67),
        (21.3, 118.51, 4.67),
    ],
    "Stair",
)
check([(0, 119.4, 0.12), (-4.4, 119.4, 0.12), (-4.4, 133, 0.12)], "Library")
check([(51, 87, 0.04), (51, 83, 0.12)], "East dining")
check([(61, 99, 0.04), (55.15, 99, 0.12), (55.15, 104.63, 0.12), (52.9, 104.63, 0.12)], "Trainer entry")
check(
    [
        (55, 115.24, 0.12),
        (53.356, 115.24, 0.12),
        (48.936, 115.24, 2.395),
        (48, 115.24, 2.395),
        (48, 113.26, 2.395),
        (48.936, 113.26, 2.395),
        (53.356, 113.26, 4.67),
        (55, 113.26, 4.67),
        (55, 104.63, 4.67),
        (52.9, 104.63, 4.67),
    ],
    "Council landing",
)


for side, direction in [(-1, "West"), (1, "East")]:
    check(
        [
            (side * x, y, 0.1)
            for x, y in [
                (30, 119),
                (36.28, 119),
                (45.1, 123),
                (48.25, 123),
                (52.1, 125.95),
                (55.2, 125.95),
                (55.2, 114.3),
            ]
        ],
        direction + " teaching passage",
    )
    check(
        [(side * x, y, 0.06) for x, y in [(12.97, 65.37), (13.95, 64.27), (45.14, 63), (46.5, 63)]],
        direction + " dining passage",
    )

for side, name in [(-1, "West"), (1, "East")]:
    for k in range(3):
        z = 0.12 + k * 4.55
        check([(55 * side, 98, z), (55 * side, 148.4, z)], f"{name} corridor {k + 1}")
        for y in [104.63, 110, 125.95, 136.61, 147.27]:
            # The Patisserie wall lining is only 69 mm thick.
            check([(55 * side, y, z), (52.83 * side, y, z)], f"{name} room {k + 1}/{y}", step=0.05)
        if k < 2:
            check(
                [
                    (x * side, y, z + dz)
                    for x, y, dz in [
                        (55, 115.24, 0),
                        (53.356, 115.24, 0),
                        (48.936, 115.24, 2.275),
                        (48.05, 115.24, 2.275),
                        (48.05, 113.26, 2.275),
                        (48.936, 113.26, 2.275),
                        (53.356, 113.26, 4.55),
                        (55, 113.26, 4.55),
                    ]
                ],
                f"{name} stair {k + 1}",
            )

for w, y, dx in [(12, 140.4, -3), (30, 153, 0)]:
    x = -27 + w / 2 - 2.017
    south = y - (4.33 if w == 30 else 2.186)
    upper_y = y - 4.366 if w == 30 else south
    entry = [(-27 + dx, y - w / 6 - 2, 0.039)]
    if w == 30:
        entry.append((-27, south, 0.12))
    check(
        entry
        + [
            (-20.9 if w == 30 else -27 + dx, south, 0.12),
            (x - 0.841, south, 0.12),
            (x - 0.841, y - 1.78, 0.12),
            (x - 0.841, y + 1.405, 2.395),
            (x - 0.841, y + 1.951, 2.395),
            (x + 0.841, y + 1.951, 2.395),
            (x + 0.841, y + 1.405, 2.395),
            (x + 0.841, y - 1.78, 4.67),
            (x + 0.841, upper_y, 4.67),
            (-19.111 if w == 30 else -27, upper_y, 4.67),
        ],
        f"North court {w} m",
    )

facilities = {
    "Store": [(13.53, 192, 0.042), (13.53, 207, 0.055), (20, 207, 0.055)],
    "Team": [(107, 34, 0.04), (107, 54.375, 0.05), (92.48, 54.375, 0.06)],
    "Pool": [
        (144, 27.78, 0.03),
        (144, 30.72, 0.03),
        (144, 33.94, 1.66),
        (144, 41.02, 1.66),
        (138.35, 41.02, 1.66),
    ],
    "Gallery": [
        (107, 43.875, 0.05),
        (92.913, 43.875, 0.05),
        (92.913, 42.16, 0.05),
        (92.913, 37.04, 3.745),
        (92.913, 36.659, 3.745),
        (91.18, 36.659, 3.745),
        (91.18, 45.932, 3.745),
        (94.21, 45.932, 3.745),
        (94.21, 62, 3.745),
    ],
    "Dance": [(-45, 160, 0.04), (-45, 166, 0.05), (-35, 166, 0.05)],
    "Music": [
        (-45, 160, 0.04),
        (-45, 166, 0.05),
        (-45.848, 166, 0.05),
        (-45.848, 169.26, 0.05),
        (-45.848, 172.952, 2.214),
        (-45.848, 173.6, 2.214),
        (-44.152, 173.6, 2.214),
        (-44.152, 172.955, 2.214),
        (-44.152, 169.263, 4.378),
        (-44.152, 166, 4.378),
        (-38, 166, 4.378),
    ],
    "Barre": [
        (-45.848, 166, 4.378),
        (-45.848, 169.26, 4.378),
        (-45.848, 172.952, 6.448),
        (-45.848, 173.6, 6.448),
        (-44.152, 173.6, 6.448),
        (-44.152, 172.955, 6.448),
        (-44.152, 169.263, 8.518),
        (-44.152, 166, 8.518),
        (-38, 166, 8.518),
    ],
    "Fitness": [(167.5, 27.78, 0.03), (167.5, 53, 0.05)],
    "Tunnel": [(0, 189, 0.04), (0, 219, 0.04)],
    "Stage": [
        (143, 119, 0.04),
        (114, 119, 0.04),
        (114, 130.6, 0.04),
        (113.71, 130.6, 0.04),
        (112.21, 130.6, 0.875),
        (111, 130.6, 0.875),
    ],
}

for name, route in facilities.items():
    check(route, "Training / " + name)
check([(-84, 68, 0), (-98, 68, 0), (-98, 63.8, 0)], "Pitch")
check(
    [
        (-84, 68, 0),
        (-100.5, 68, 0),
        (-100.5, 77, 0),
        (-100.5, 78.7, 0.482),
        (-100.5, 79.91, 0.482),
        (-102.66, 79.91, 0.482),
        (-102.66, 80.946, 0.482),
        (-102.66, 85.475, 3.76),
        (-102.66, 86.1, 3.76),
        (-105.34, 86.1, 3.76),
        (-105.34, 85.352, 3.76),
        (-106.54, 85.352, 3.76),
    ],
    "Team room",
)
check([(0, -24, 0.04), (0, 0, 0.04)], "Crossing")
for label, path in [
    (
        "West service",
        [(-51, 87), (-51, 82.11), (-55.86, 82.11), (-55.86, 78.24), (-51, 78.24), (-51, 50.3)],
    ),
    ("West bay", [(-51, 73.91), (-42.96, 73.91)]),
    ("West entrance", [(-51, 62.96), (-43.84, 62.96)]),
    ("East service", [(51, 87), (51, 82.27), (54.476, 82.27), (54.476, 79.8), (54.476, 49.7)]),
    ("East entrance", [(43.95, 63), (50.223, 63), (50.223, 60.28), (51.12, 60.28)]),
    ("East bay", [(42.87, 73.73), (50.223, 73.73), (50.223, 69.17)]),
    ("East dining room", [(51, 82.26), (50.223, 82.26), (50.223, 73.73)]),
]:
    check(
        [
            (x, y, 0.04 if y > 84 else (0.393 if x > 54 and y <= 79.8 or x == 51.12 else 0.12))
            for x, y in path
        ],
        label,
    )
for name, points in json.loads(scene.get("South garden walks", "{}")).items():
    check(points, name)
for k in range(3):
    z = 0.12 + 4.55 * k
    check([(-8.47, 118.4, z), (8.53, 118.4, z), (8.53, 122.35, z)], f"Front gallery {k + 1}")
    for x in [-4.4, 4.4]:
        check([(0, 119.4, z), (x, 119.4, z), (x, 133, z)], f"Library {k + 1} / {x}")
    if k == 1:
        check(
            [
                (-1.4, 118.4, z),
                (-1.4, 121.5, z),
                (-1.4, 125.93, z + 2.275),
                (-1.4, 126.48, z + 2.275),
                (1.36, 126.48, z + 2.275),
                (1.36, 125.93, z + 2.275),
                (1.36, 121.5, z + 4.55),
                (1.36, 118.4, z + 4.55),
            ],
            "Upper stair",
        )
check([(0, 116.39, 0.12), (2.08, 116.39, 0.12)], "Visitor desk")
check([(0, 116.16, 0.12), (-3.23, 116.16, 0.12)], "Slippers")
check([(4.15, 118.94, 0.12), (4.15, 116.84, 0.12)], "Clerk")
check([(-44.19, 18, 0.031), (-44.19, 33.3, 0.031)], "Glasshouse")
check(
    [(44.33, 18, 0.037)]
    + [(44.33, 25.633 + y, 0.148 + 0.614 * (1 - (y / 6.32) ** 2)) for y in range(-6, 7)]
    + [(44.33, 33.3, 0.037)],
    "Bridge",
)
check(
    [(9.97, 0, 0.04), (9.97, 19.76, 0.04), (21, 19.76, 0.038), (21, 17.05, 0.032), (44.33, 17.05, 0.032)],
    "Eastern approach",
)
check(
    [(9.97, 19.76, 0.04), (16.32, 19.76, 0.04), (16.32, 10.053, 0.04), (21.462, 10.053, 0.163)],
    "Visitors' lodge",
)
check([(-33.248, -5.9, 0.043), (-33.248, -6.553, 0.12), (-33.248, -7.549, 1.068)], "Coach entrance")
print(f"{len(successes)} routes passed, {len(failures)} routes failed")
if failures:
    raise AssertionError("Check the route diagnostics above.")
