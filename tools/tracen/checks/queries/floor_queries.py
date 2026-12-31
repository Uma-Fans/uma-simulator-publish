"""Accelerate the walking checks by selecting meshes in a four-metre grid.

All evaluated mesh instances use their own world transforms and bounds. The
narrow test uses Blender's mesh ray cast, including modifiers. Nearby geometry
is selected by bounding boxes only, never by name, collection or material.
"""

from collections import defaultdict
from math import floor

from mathutils import Vector


class Floors:
    def __init__(self, depsgraph):
        self.grid = defaultdict(list)
        self.wide = []
        for child in depsgraph.object_instances:
            if child.object.type != "MESH" or child.object.hide_render:
                continue
            # A generated instance can refer to a temporary Object that expires
            # as the iterator advances. Keep the evaluated source for ray casts
            # and copy the placement while the instance is still valid.
            obj = child.object.original.evaluated_get(depsgraph)
            matrix = child.matrix_world.copy()
            inverse = matrix.inverted_safe()
            v = inverse.to_3x3() @ Vector((0, 0, -1))
            x, y, z = zip(*(matrix @ Vector(p) for p in obj.bound_box))
            a, b, c, d, lo, hi = (
                min(x) - 0.002,
                max(x) + 0.002,
                min(y) - 0.002,
                max(y) + 0.002,
                min(z) - 0.002,
                max(z) + 0.002,
            )
            info = (a, b, c, d, lo, hi, obj, matrix, inverse, v.normalized(), 2.401 * v.length)
            if (b - a) * (d - c) > 10000:
                self.wide.append(info)
            else:
                for i in range(floor(a / 4), floor(b / 4) + 1):
                    for j in range(floor(c / 4), floor(d / 4) + 1):
                        self.grid[i, j].append(info)

    def below(self, p):
        start = p + Vector((0, 0, 1.79))
        x, y, z = start
        found = None
        best = z - 2.4
        for cells in (self.grid[floor(x / 4), floor(y / 4)], self.wide):
            for x1, x2, y1, y2, z1, z2, obj, matrix, inv, v, length in cells:
                if not (x1 <= x <= x2 and y1 <= y <= y2 and best <= z2 and z >= z1):
                    continue
                hit, point, _, _ = obj.ray_cast(inv @ start, v, distance=length)
                if hit:
                    h = (matrix @ point).z
                    if best <= h <= z + 0.0001:
                        best = h
                        found = obj
        return found, best
