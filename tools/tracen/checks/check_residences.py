"""Inspect floor continuity at all eight residences in a saved academy scene.

Run in Blender after opening the assembled file. These rays catch missing
floors and displaced furniture on the sampled paths. They do not test
headroom or the clearance of a moving character.
"""

import sys
from itertools import pairwise
from math import ceil
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from queries.floor_queries import Floors


def routes():
    """Supply (description, waypoints) in each building's local coordinate frame."""
    yield (
        "entrance",
        [
            (0, -12, 0.05),
            (0, -4.89, 0.065),
            (0, -3.837, 0.45),
            (0, -0.557, 0.45),
            (1.841, -0.557, 0.45),
            (1.841, 6.613, 0.45),
        ],
    )
    yield (
        "garden",
        [
            (0, 6.61, 0.45),
            (0, 9.29, 0.45),
            (0, 10.12, 0.055),
            (0, 31.48, 0.056),
            (5.689, 31.48, 0.051),
            (5.689, 10.819, 0.051),
        ],
    )
    for side in (-1, 1):
        yield (
            "dining" if side < 0 else "lounge",
            [(1.84, 6.615, 0.45), (7.8 * side, 6.615, 0.45), (7.8 * side, 4.033, 0.45)],
        )
    for floor in range(4):
        z = 0.45 + 3.5 * floor
        if floor < 3:
            yield (
                "main stair",
                [
                    (1.84, 6.619, z),
                    (-0.617, 6.619, z),
                    (-0.617, 4.58, z),
                    (-0.617, 1.543, z + 1.75),
                    (-0.617, 0.873, z + 1.75),
                    (0.617, 0.873, z + 1.75),
                    (0.617, 1.543, z + 1.75),
                    (0.617, 4.58, z + 3.5),
                    (0.617, 6.619, z + 3.5),
                ],
            )
            yield (
                "rear stair",
                [
                    (-5.446, 33.906, z),
                    (-5.446, 34.88, z),
                    (-5.446, 37.485, z + 1.75),
                    (-5.446, 38.04, z + 1.75),
                    (-7.554, 38.04, z + 1.75),
                    (-7.554, 37.485, z + 1.75),
                    (-7.554, 34.88, z + 3.5),
                    (-7.554, 33.906, z + 3.5),
                ],
            )
        yield (
            "gallery",
            [
                (x, y, z)
                for x, y in [
                    (-7.726, 6.615),
                    (7.726, 6.615),
                    (7.726, 33.906),
                    (-7.726, 33.906),
                    (-7.726, 6.615),
                ]
            ],
        )
        for side in (-1, 1):
            if floor:
                for bay in (1, 2):
                    x = side * 5.2 * bay
                    yield "twin", [(0.65, 6.619, z), (x, 6.619, z), (x, 3.111, z)]
            for bay in range(5):
                y = 10.5 + 5 * bay
                yield "single", [(side * 7.726, y, z), (side * 10.423, y, z)]
        for bay in [0, 2, 3, 4, 5]:
            x = (bay - 2.5) * 13 / 3
            yield "rear amenities", [(7.726, 33.906, z), (x, 33.906, z), (x, 35.424, z)]


def inspect(floors, name, points):
    for a, b in pairwise(points):
        segment = b - a
        normal = Vector((-segment.y, segment.x, 0)).normalized()
        count = ceil(segment.length / 0.24)
        for i in range(count + 1):
            center = a.lerp(b, i / count)
            for offset in (-0.24, 0, 0.24):
                at = center + offset * normal
                obj, h = floors.below(at)
                if not obj or abs(h - at.z) > 0.25:
                    cause = f"{obj.name} at {h:.2f} m" if obj else "no floor"
                    raise AssertionError(
                        f"{name} interrupted near {tuple(round(q, 2) for q in at)} by {cause}"
                    )


def check():
    bpy.context.view_layer.update()
    grid = Floors(bpy.context.evaluated_depsgraph_get())
    total = 0
    for side, belt in [(-1, "East"), (1, "West")]:
        for i in range(4):
            cx, cy = -29 - side * 18, -44 - 32 * i
            for label, points in routes():
                world = [Vector((cx - side * y, cy + side * x, z)) for x, y, z in points]
                inspect(grid, f"{belt} {i + 1} {label}", world)
                total += 1
            print(f"{belt} {i + 1} passed", flush=True)
    assert total == 688, total
    print(f"Verified {total} residence routes", flush=True)


if __name__ == "__main__":
    check()
