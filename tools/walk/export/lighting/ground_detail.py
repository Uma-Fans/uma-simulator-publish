"""Make small non-colliding ground details from the baked surface survey.

Coordinates, sizes and planting are specific to this campus. The map
itself remains authoritative for the surface and height under each accent.
"""

import argparse
import struct
from collections import defaultdict
from math import cos, floor, sin, tau
from pathlib import Path
from random import Random

import numpy as np
from bake_light import send
from campus_stream import header, opaque_surfaces
from scipy import ndimage

PITCH = 384 / 4096
TILE = 16
NORTH = 272


def radial(a, length, height=0):
    return np.array([length * cos(a), height, length * sin(a)])


class Patch:
    def __init__(self, name, near, far):
        self.name, self.fade = name, (near, far)
        self.points, self.normals, self.colours, self.uv = [], [], [], []
        self.tiles = defaultdict(list)

    def triangle(self, a, b, c, colour, wind=0.0, metal=0.0, soft=0.0, tip=0.0):
        # Render both sides. Curved blade normals follow the light near the
        # tips while the roots stay tucked into the surrounding turf.
        a, b, c = map(np.asarray, (a, b, c))
        n = np.cross(c - a, b - a)
        n = n / max(1e-12, np.linalg.norm(n))
        if n[1] < 0:
            n = -n
        for p in (a, b, c):
            normal = n * (1 - soft) + soft * np.array([0, 1.0, 0])
            self.normals.append(normal / max(np.linalg.norm(normal), 1e-12))
            height = np.clip(p[1] / tip, 0, 1) if tip else 1
            self.colours.append([*(np.array(colour) * (0.38 + 0.62 * height)), 1.0])
            self.points.append(p)
            self.uv.append([wind * height**2, metal])

    def quad(self, a, b, c, d, *args, **kw):
        self.triangle(a, b, c, *args, **kw)
        self.triangle(a, c, d, *args, **kw)

    def place(self, x, y, z, angle, width=1.0, height=1.0, tint=(1, 1, 1)):
        s, c = sin(angle) * width, cos(angle) * width
        # MultiMesh stores 3 by 4 row-major transforms followed by custom data.
        tile = 64 if self.fade[1] > 100 else TILE
        self.tiles[floor(x / tile), floor(z / tile)].append(
            [c, 0, -s, x, 0, height, 0, y, s, 0, c, z, *tint, 1]
        )

    def write(self, output):
        send(output, np.frombuffer(self.name.encode(), np.uint8), np.uint8)
        output.write(struct.pack("<ff", *self.fade))
        for values in (self.points, self.normals, self.colours, self.uv):
            send(output, values)
        output.write(struct.pack("<I", len(self.tiles)))
        for instances in self.tiles.values():
            send(output, instances)
        print(
            f"{self.name}: {len(self.points) // 3} triangles, {sum(map(len, self.tiles.values()))} instances, {len(self.tiles)} tiles"
        )


def blades(rng, name, reeds=False):
    patch = Patch(name, 30 if reeds else 10, 52 if reeds else 19)
    u = rng.uniform
    for i in range(21 if reeds else 10):
        angle = i * 2.4 + u(-0.55, 0.55)
        length = u(0.31, 0.93) if reeds else u(0.046, 0.113)
        width = u(0.006, 0.018) if reeds else u(0.002, 0.005)
        start = radial(angle, u(0, 0.15 if reeds else 0.075), -0.006)
        curl = length * u(0.06, 0.81)
        mid = start + radial(angle, 0.24 * curl, length * 0.61)
        end = start + radial(angle + 0.19, curl, length)
        edge = radial(angle + 1.57, width)
        tint = np.array([0.066, 0.183, 0.041] if reeds else [0.119, 0.265, 0.041]) * u(0.65, 1.22)
        settings = {"wind": 0.049 if reeds else 0.017, "soft": 0.46, "tip": length}
        patch.quad(start - edge, start + edge, mid + 0.73 * edge, mid - 0.73 * edge, tint, **settings)
        patch.triangle(mid - 0.73 * edge, mid + 0.73 * edge, end, tint, **settings)
        if reeds and i % 5 == 0:
            top = end + radial(angle, 0.03, 0.135)
            for a in (0.0, tau / 4):
                axis = radial(a, 0.0033)
                patch.quad(mid - axis, mid + axis, top + axis, top - axis, [0.122, 0.167, 0.052], **settings)
            for j in range(15):
                a = j * 2.4
                p = end + (top - end) * (j / 15)
                patch.triangle(
                    p,
                    p + radial(a, 0.009, 0.018),
                    p + radial(a + 0.86, 0.007, 0.038),
                    [0.255, 0.183, 0.087],
                    **settings,
                )
    return patch


def clipped_turf(survey, names):
    """A fine, short cut for the racecourse and the two mowing directions."""
    patch = Patch("Cut rye", 6, 13)
    rng = Random(473)
    for i in range(26):
        a = rng.uniform(0, tau)
        start = radial(a, 0.116 * rng.random() ** 0.5, -0.003)
        edge = radial(a + 1.57, rng.uniform(0.0014, 0.0032))
        h = rng.uniform(0.025, 0.056)
        tip = start + radial(a, rng.uniform(0.004, 0.023), h)
        colour = np.array([0.134, 0.266, 0.044]) * rng.uniform(0.76, 1.31)
        patch.triangle(start - edge, start + edge, tip, colour, wind=0.004, soft=0.71, tip=h)

    rows = [
        i
        for i, label in enumerate(names)
        if label.startswith(("Athletics • Bermuda grass", "Athletics • Irish rye", "Football turf •"))
    ]
    sample = np.random.default_rng(27806)
    j, i = np.nonzero(np.isin(survey[:, :, 0], rows))
    # Place only on the cut surface, leaving lane markings and sand clear.
    x, z = (i + 0.5) * PITCH - 192, (j + 0.5) * PITCH - NORTH
    growth = (
        0.52
        + 0.18 * np.sin(3.56 * x + z)
        + 0.13 * np.sin(z * 1.8 - x * 0.96)
        + 0.17 * np.cos(z * 0.87 + x * 0.67)
    )
    for k in np.nonzero(sample.random(len(i)) < (0.019 + 0.057 * growth))[0]:
        tone = rng.uniform(0.69, 0.97)
        patch.place(
            x[k],
            survey[j[k], i[k], 1] / 1000,
            z[k],
            rng.uniform(0, tau),
            rng.uniform(0.68, 1.18),
            0.63 + growth[k] * 0.57,
            (tone, tone, 1.0),
        )
    return patch


def rosette(rng, fallen=False):
    patch = Patch("Fallen leaves" if fallen else "Plantain", 11, 21)
    for i in range(1 if fallen else 8):
        a = i * 2.4
        length = rng.uniform(0.075, 0.153)
        width = 0.16 * length
        h = 0.009 if fallen else rng.uniform(0.023, 0.117)
        axis = radial(a, length, h)
        base = np.array([0, 0.002, 0])
        rib = base + axis * 0.49
        colour = np.array([0.155, 0.245, 0.034] if fallen else [0.083, 0.214, 0.026]) * rng.uniform(0.77, 1.2)
        for sign in (-1, 1):
            side = radial(a + sign * 1.57, width, 0.006)
            p = base + axis * 0.32 + side
            q = base + axis * 0.67 + side * 0.84
            settings = {"wind": 0 if fallen else 0.014, "soft": 0.35, "tip": 0 if fallen else h}
            patch.triangle(base, p, rib, colour, **settings)
            patch.triangle(rib, p, q, colour * 0.94, **settings)
            patch.triangle(q, base + axis, rib, colour * 1.15, **settings)
        if fallen:
            edge = radial(a + 1.57, 0.0016)
            patch.triangle(-0.25 * axis + base, edge + base, base - edge, [0.12, 0.071, 0.017])
    return patch


def aquatic(rng):
    patch = Patch("Floating rosettes", 14, 36)
    # Small notched leaves catch a thin rim of light at the water line.
    for i in range(9):
        p = radial(2.4 * i, rng.uniform(0.01, 0.18), rng.uniform(0.0, 0.004))
        r = rng.uniform(0.014, 0.06)
        colour = np.array([0.102, 0.217, 0.047]) * rng.uniform(0.74, 1.16)
        for j in range(10):
            a = i + j * 0.57
            patch.triangle(p, p + radial(a, r, 0.004), p + radial(a + 0.57, r, 0.004), colour)
    return patch


def stone(rng):
    patch = Patch("Waterline cobbles", 22, 45)
    points = [radial(i * tau / 9, rng.uniform(0.71, 1.0), rng.uniform(-0.11, 0.09)) for i in range(9)]
    upper = [p * 0.76 + [0.071, rng.uniform(0.32, 0.59), 0.01] for p in points]
    for i in range(9):
        colour = np.array([0.049, 0.058, 0.043]) * rng.uniform(0.85, 1.24)
        patch.quad(points[i - 1], points[i], upper[i], upper[i - 1], colour)
        patch.triangle(upper[i - 1], upper[i], [0, 0.65, 0], 1.19 * colour, soft=0.28)
    return patch


def ironwork(cover):
    patch = Patch("Inspection cover" if cover else "Slot drain", 29, 48)
    dark, rim, face = [0.014, 0.012, 0.011], [0.092, 0.081, 0.071], [0.044, 0.041, 0.039]

    def band(x, z, w, d, y, colour, angle=0.0):
        p = np.array([x, y, z])
        u, v = radial(angle, w * 0.5), radial(angle + tau / 4, d * 0.5)
        patch.quad(p - u - v, p + u - v, p + u + v, p - u + v, colour, metal=0.68)

    if cover:
        for radius, y, colour in (
            (0.303, 0.0016, dark),
            (0.286, 0.003, rim),
            (0.274, 0.004, dark),
            (0.263, 0.005, face),
            (0.247, 0.006, rim),
            (0.239, 0.007, face),
        ):
            for i in range(44):
                patch.triangle(
                    [0, y, 0],
                    radial(i * tau / 44, radius, y),
                    radial((i + 1) * tau / 44, radius, y),
                    colour,
                    metal=0.66,
                )
        for k in range(-5, 6):
            for j in range(-5, 6):
                if k * k + j * j < 29:
                    band(k * 0.04, j * 0.04, 0.029, 0.008, 0.008, rim, 0.78 if (k + j) % 2 else -0.78)
        for x in [-0.214, 0.214]:
            band(x, 0, 0.029, 0.067, 0.009, dark)
    else:
        band(0, 0, 0.285, 0.66, 0.0016, dark)
        for x in [-0.129, 0, 0.129]:
            band(x, 0, 0.017, 0.647, 0.004, rim)
        for i in range(17):
            band(0, i * 0.039 - 0.312, 0.257, 0.014, 0.005, face)
            band(0, i * 0.039 - 0.316, 0.249, 0.004, 0.006, rim)
    return patch


def sprig(directory):
    """Coverage, reflectance and folded normal for one zelkova leaf spray."""
    y, x = np.mgrid[:512, :256].astype(np.float32)
    x = (x - 127.5) / 512
    y = (y + 0.5) / 512
    coverage = (abs(x) < (0.007 - 0.004 * y)) & (y < 0.87)
    gain = np.full_like(y, 0.45)
    nx, ny = np.zeros_like(y), np.zeros_like(y)
    leaves = [
        (0.042, 0.097, 0.303, 0.039),
        (0.113, -0.133, 0.365, 0.056),
        (0.201, 0.182, 0.472, 0.065),
        (0.306, -0.227, 0.52, 0.074),
        (0.378, 0.196, 0.615, 0.069),
        (0.46, -0.159, 0.711, 0.065),
        (0.543, 0.106, 0.789, 0.061),
        (0.604, -0.086, 0.838, 0.044),
        (0.677, 0.012, 0.992, 0.047),
    ]
    for i, (root, u, v, width) in enumerate(leaves):
        length = np.hypot(u, v - root)
        a, b = u / length, (v - root) / length
        t = ((y - root) * b + x * a) / length
        w = ((y - root) * a - x * b) / width
        side = np.abs(w)
        ribs = np.cos(51 * t - 6 * side - 0.97 * side**2)
        shape = np.sin(np.pi * np.clip(t, 0, 1)) ** 0.72 * (1.17 - 0.38 * t)
        mask = side < shape * (1 + 0.048 * ribs)
        coverage |= mask
        vein = 0.25 * np.exp(-180 * w * w) + 0.093 * np.maximum(ribs, 0) ** 7
        gain[mask] = (0.49 + 0.075 * (i % 3) + 0.17 * t + vein - 0.103 * side)[mask]
        fold = 0.37 * np.tanh(w * 5) + 0.095 * ribs + 0.04 * sin(i)
        curl = 0.54 * t - 0.25
        nx[mask] = (-fold * b + curl * a)[mask]
        ny[mask] = (fold * a + curl * b)[mask]
    texture = np.dstack([coverage, gain, 0.5 + 0.5 * nx, 0.5 + 0.5 * ny])
    np.clip(texture * 255, 0, 255).astype(np.uint8).tofile(directory / "sprig.rgba")


def leaf_cover(directory):
    """Repeatable 1.8 m projection for mid-distance foliage and crown edges."""
    rng = Random(314)
    size = 512
    texture = np.empty((size, size, 4), np.float32)
    texture[:] = [0.0, 0.27, 0.5, 0.5]
    dx, dy = np.mgrid[-15:16, -15:16]
    for _ in range(329):
        center = np.array([rng.random(), rng.random()]) * size
        phase = rng.uniform(-3.14, 3.14)
        length = rng.uniform(28.0, 59.0)
        branch = np.array([cos(phase), sin(phase)]) * length
        tint = rng.uniform(0.44, 0.74)
        for j in range(8):
            a = phase + (-1 if j % 2 else 1) * rng.uniform(0.18, 1.25)
            mid = center + branch * (j / 7 - 0.5)
            radius = rng.uniform(7.0, 14.0)
            width = radius * rng.uniform(0.29, 0.47)
            row, col = (dx + int(mid[0])) % size, (dy + int(mid[1])) % size
            u = (dx * cos(a) + dy * sin(a)) / radius
            v = (dy * cos(a) - dx * sin(a)) / width
            mask = (np.abs(u) ** 1.55 + np.abs(v) ** 1.55) < 1.0
            light = tint + 0.13 * u - 0.1 * v + 0.16 * np.exp(-65 * v * v)
            fold = 0.51 * np.tanh(6 * v)
            nx = -0.5 * fold * sin(a) + 0.15 * u * cos(a)
            ny = 0.5 * fold * cos(a) + 0.15 * u * sin(a)
            texture[row[mask], col[mask]] = np.column_stack(
                [np.ones(mask.sum()), light[mask], 0.5 + nx[mask], 0.5 + ny[mask]]
            )
    np.clip(texture * 255, 0, 255).astype(np.uint8).tofile(directory / "cover.rgba")


def hummocks(survey, names):
    """Shallow rolls on exposed soil. The walk capsule stays on the datum."""
    rng = Random(103)
    sample = np.random.default_rng(4516)
    for name, span, density in [
        ("Lawn • midsummer", 1.38, 0.116),
        ("Avenue • Tree pit • clover turf", 0.4, 1.2),
    ]:
        patch = Patch("Turf relief " + name, 25, 43)
        row = names.index(name)
        # Keep each MultiMesh placement uniformly scaled. A centimetre
        # vertical scale on a metre-wide mesh rotates its normals almost
        # horizontal in the instanced depth pass, leaving black circles.
        rise = 0.015 if span > 1 else 0.024
        # Every perimeter vertex returns to the original plane, so adjacent
        # grass and the raised patches share the exact same scan coordinates.
        rings = []
        for t in [0.31, 0.65, 1.0]:
            ring = [
                radial(a, t * (0.91 + 0.05 * sin(a * 3)), rise * (1.0 - t * t) ** 2)
                for a in np.arange(10) * tau / 10
            ]
            for i in range(10):
                if not rings:
                    patch.triangle([0, rise, 0], ring[i - 1], ring[i], [1, 1, 1])
                else:
                    patch.quad(rings[-1][i - 1], ring[i - 1], ring[i], rings[-1][i], [1, 1, 1])
            rings.append(ring)
        for i, p in enumerate(patch.points):
            r2 = p[0] * p[0] + p[2] * p[2]
            normal = np.array([4 * rise * p[0] * (1 - r2), 1.0, 4 * rise * p[2] * (1 - r2)])
            patch.normals[i] = normal / np.linalg.norm(normal)
            patch.uv[i] = [row, 0.0]
        mask = survey[:, :, 0] == row
        inside = ndimage.distance_transform_edt(mask) * PITCH
        valid = (inside > 0.65 * span) & (sample.random(mask.shape) < density * PITCH**2)
        for j, i in zip(*np.nonzero(valid)):
            r = min(inside[j, i] - 0.055, rng.uniform(0.71, 1.46) * span)
            patch.place(
                (i + 0.5) * PITCH - 192,
                survey[j, i, 1] / 1000 - 0.001,
                (j + 0.5) * PITCH - NORTH,
                rng.uniform(0, tau),
                r,
                r,
            )
        if patch.tiles:
            yield patch


def street_verges(directory, names, grass, herbs, fallen):
    """Extend the grass and leaf batches to the outer roads and front gardens."""
    survey = np.memmap(directory / "outer.bin", mode="r", dtype=np.int16, shape=(3072, 3072, 2))
    contacts = np.memmap(directory / "verges.rgba", mode="r", dtype=np.uint8, shape=(3072, 3072, 4))
    lawns = [
        names.index(name) for name in ("Lawn • midsummer", "Town   /   Public lawn", "Lanes • Front lawn")
    ]
    asphalt = [names.index(name) for name in ("Road • aggregate", "Town   /   Asphalt")]
    rng = Random(28737)
    u = rng.uniform
    sample = np.random.default_rng(9844)
    x = (np.arange(3072) + 0.5) * 0.25 - 384
    for row in range(0, 3072, 128):
        z = (row + np.arange(128)[:, None] + 0.5) * 0.25 - 494
        cells = survey[row : row + 128]
        sky = contacts[row : row + 128, :, 1] / 255
        roots = contacts[row : row + 128, :, 3] / 255
        edge = np.clip(1 - np.abs(contacts[row : row + 128, :, 2].astype(float) - 128) / 63, 0, 1)
        # Exclude the inner survey. Fill gaps at the road edge, leaving
        # the sand, roofs, terraces and house interiors untouched.
        outside = (np.abs(x) > 192) | (np.abs(z + 80) > 192)
        planted = outside & np.isin(cells[..., 0], lawns) & (sky > 0.15) & (roots > 0.24)
        patch = 0.55 + 0.27 * np.cos(x * 0.83 + z * 3.73) + 0.18 * np.sin(x * 4.92 - z * 1.5)
        density = (0.30 + 4.32 * edge + 1.2 * (1 - roots)) * patch
        chosen = planted & (sample.random(edge.shape) < density * 0.25**2)
        for j, i in zip(*np.nonzero(chosen)):
            group = herbs if rng.random() < 0.074 else grass
            width = u(0.72, 1.18)
            height = (0.51 + 0.95 * edge[j, i] + patch[j, i] * 0.45) * width
            tint = (u(0.71, 1.06), u(0.6, 0.93), u(0.83, 1.15))
            group.place(
                x[i] + u(-0.083, 0.083),
                cells[j, i, 1] / 1000,
                z[j, 0] + u(-0.083, 0.083),
                u(0, tau),
                width,
                height,
                tint,
            )
        kerb = outside & np.isin(cells[..., 0], asphalt) & (edge > 0.1)
        debris = kerb & (sample.random(edge.shape) < 0.14 * edge**2 * (1.1 - sky))
        for j, i in zip(*np.nonzero(debris)):
            size = u(0.55, 1.12)
            fallen.place(
                x[i], cells[j, i, 1] / 1000 + 0.0012, z[j, 0], u(0, tau), size, size, (0.92, 0.64, 0.6)
            )


def rooflines(source, names):
    """Derive roof ridges from the surrounding blocks, preserving every house."""
    rng = Random(5731)
    aerial = Patch("Television aerial", 100, 157)
    vent = Patch("Roof vents", 172, 235)
    silver, steel, ceramic = [0.24, 0.242, 0.232], [0.056, 0.063, 0.07], [0.175, 0.106, 0.079]

    def box(target, center, sizes, tint):
        offsets = np.array([[a, b, c] for a in (-0.5, 0.5) for b in (-0.5, 0.5) for c in (-0.5, 0.5)])
        corners = center + offsets * sizes
        for face in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
            target.quad(*corners[face], tint, metal=0.32)

    box(aerial, [0, 0.89, 0], [0.034, 2.2, 0.034], steel)
    box(aerial, [0, 1.91, 0], [0.04, 0.04, 1.07], silver)
    for i in range(6):
        box(aerial, [0, 1.93, 0.176 * i - 0.44], [0.92 - 0.068 * i, 0.021, 0.021], steel)
    box(vent, [0, 0.241, 0], [0.407, 1.52, 0.48], ceramic)
    box(vent, [0, 1.0, 0], [0.48, 0.136, 0.53], steel)
    box(vent, [0, 1.127, 0], [0.231, 0.17, 0.198], silver)
    box(vent, [0, 1.235, 0], [0.351, 0.07, 0.31], steel)
    tiles = [i for i, n in enumerate(names) if n.startswith("Horizon • Ridge tiles")]
    for labels, transforms, vertices, uv, _ in opaque_surfaces(source):
        if not labels[0].startswith(("Residential block", "Garden lane")):
            continue
        roofs = vertices[np.isin(uv[:, 0], tiles)]
        # horizon.residence_block has two rows of five lots with 13.19 m
        # pitch. Several of the lots deliberately contain pocket gardens.
        for side in (-1, 1):
            for lot in range(-2, 3):
                pts = roofs[(roofs[:, 2] * side > 0) & (np.abs(roofs[:, 0] - lot * 13.19) < 6.5)]
                if not len(pts):
                    continue
                y = pts[:, 1].max()
                cap = pts[pts[:, 1] > y - 0.14]
                lo, hi = cap.min(0), cap.max(0)
                for pose in transforms:
                    if rng.random() > 0.59:
                        continue
                    p = 0.5 * (lo + hi)
                    p[0] += rng.uniform(-0.32, 0.32) * (hi[0] - lo[0])
                    p[1] = y
                    x, b, z = p @ pose[:3] + pose[3]
                    target = aerial if rng.random() < 0.36 else vent
                    if max(abs(x), abs(z)) > 765:
                        continue
                    angle = rng.uniform(0, tau) if target == aerial else 0.0
                    k = rng.uniform(0.72, 1.15)
                    target.place(
                        x,
                        b,
                        z,
                        angle,
                        k,
                        rng.uniform(0.69, 1.19),
                        rng.choice([(1.0, 1.0, 1.0), (0.68, 0.81, 0.99), (0.6, 0.62, 0.64)]),
                    )
    return [aerial, vent]


def layout(source, directory):
    names, _, _ = header(source)
    sprig(directory)
    leaf_cover(directory)
    rng = Random(10887)
    u = rng.uniform
    grass = blades(rng, "Meadow")
    reed = blades(rng, "Rushes", True)
    fallen, herbs = rosette(rng, True), rosette(rng)
    small, rocks = aquatic(rng), stone(rng)
    drain, cover = ironwork(False), ironwork(True)
    all_patches = [grass, herbs, fallen, reed, small, rocks, cover, drain]
    survey = np.memmap(directory / "surfaces.bin", mode="r", dtype=np.int16, shape=(4096, 4096, 2))
    contacts = np.memmap(directory / "grounds.rgba", mode="r", dtype=np.uint8, shape=(4096, 4096, 4))
    ground = survey[:, :, 0]
    labels = np.array(names + [""])
    lawn_ids = [
        names.index(k)
        for k in (
            "Lawn • midsummer",
            "Avenue • Tree pit • clover turf",
            "Avenue • Loam • hedge borders",
            "Athletics • Clover",
        )
    ]
    paths = [
        i
        for i, s in enumerate(names)
        if s.startswith(
            (
                "Avenue • Limestone • slab",
                "Avenue • Walkway",
                "Square granite flags",
                "Court • staggered sandstone",
                "Avenue • Forecourt • sett",
                "Paths • granite chips",
            )
        )
    ]
    sample = np.random.default_rng(27156)
    # A clump follows the local cut and moisture. Keep the track, sports
    # pitches and rooms clear even where grass lies beneath the foundations.
    for rows in range(0, 4096, 256):
        section = np.s_[rows : rows + 256, :]
        cells = ground[section]
        values = contacts[section]
        x, z = (
            (np.arange(4096) + 0.5) * PITCH - 192,
            (np.arange(rows, rows + 256)[:, None] + 0.5) * PITCH - NORTH,
        )
        edge = np.clip(1.0 - np.abs(values[:, :, 2].astype(float) - 128) / 61, 0, 1)
        shade = values[:, :, 1] / 255
        d = values[:, :, 3] / 255
        noise = (
            0.5
            + 0.21 * np.sin(z * 2.3 + x * 0.9)
            + 0.19 * np.sin(x * 3.1 - z * 1.5)
            + 0.1 * np.sin(x * 0.87 + z * 0.41)
        )
        density = (0.41 + 4.5 * edge + 1.5 * (1.0 - d)) * (0.35 + noise * 1.62)
        mask = np.isin(cells, lawn_ids) & (shade > 0.23) & (d > 0.24)
        chosen = mask & (sample.random(mask.shape) < density * PITCH**2)
        for j, i in zip(*np.nonzero(chosen)):
            h = survey[rows + j, i, 1] / 1000
            span = u(0.67, 1.3)
            size = (0.49 + edge[j, i] * 0.91 + noise[j, i] * 0.36) * span
            tint = (0.68 + noise[j, i] * 0.47, u(0.64, 0.97), u(0.8, 1.1))
            patch = herbs if rng.random() < 0.08 else grass
            patch.place(x[i] + u(-0.043, 0.043), h, z[j, 0] + u(-0.043, 0.043), u(0, tau), span, size, tint)
        # Fallen summer leaf clusters favor the sheltered side of curbs.
        # A few outliers blow onto the paving, away from any planting strip.
        canopy = np.maximum(0.0, 1.0 - shade * 1.1)
        layer = (0.026 + edge**2 * 3.75 + (0.86 - d) * 0.09) * (0.07 + 2.0 * canopy) * (0.06 + 1.84 * noise)
        selected = np.isin(cells, paths) & (shade > 0.24) & (sample.random(mask.shape) < layer * PITCH**2)
        for j, i in zip(*np.nonzero(selected)):
            size = u(0.57, 1.03)
            tint = rng.choice([(0.76, 0.78, 0.91), (1.2, 1.17, 0.97), (0.83, 0.74, 0.65), (1.32, 0.51, 0.69)])
            fallen.place(x[i], survey[rows + j, i, 1] / 1000 + 0.0012, z[j, 0], u(0, tau), size, size, tint)

    def height(x, z):
        mat, mm = survey[floor((z + NORTH) / PITCH), floor((x + 192) / PITCH)]
        return labels[mat], mm / 1000

    # Following arboretum.pond's authored contour leaves the bridge open.
    for i in range(450):
        a = i * tau / 450
        radius = 1 + 0.036 * sin(3 * a) - 0.069 * cos(5 * a) + 0.029 * sin(7 * a)
        x, z = 13.99 * cos(a) * radius, -5.248 * sin(a) * radius
        if abs(x) < 1.61:
            continue
        for patch, ratio, count in [
            (rocks, u(0.92, 1.018), 1.0),
            (reed, u(0.866, 0.975), 0.47),
            (small, u(0.63, 0.91), 0.46),
        ]:
            if rng.random() > count or (patch != rocks and sin(11 * a) + sin(7 * a) < -0.37):
                continue
            px, pz = 44.33 + x * ratio, -25.633 + z * ratio
            material, base = height(px, pz)
            if material != "Lily pond • submerged silt":
                continue
            size = u(0.46, 1.13)
            tint = (u(0.77, 1.2), u(0.71, 1.0), u(0.72, 1.13))
            if patch == rocks:
                patch.place(px, base, pz, u(0, tau), 0.184 * size, u(0.163, 0.377), tint)
            elif patch == small:
                patch.place(px, 0.143, pz, u(0, tau), size, 1, tint)
            else:
                patch.place(px, base, pz, u(0, tau), size, size, tint)

    for sign in (-1, 1):
        for z in (-4.5, -16.5, -22.5, -35.5, -41.5, -53.5, -64.5, -78, -96.6, -108.3):
            x = sign * (5.82 if z > -58 else 4.91)
            material, y = height(x, z)
            if material.startswith(("Court • staggered", "Avenue • Limestone")):
                drain.place(x, y, z, 0)
    for x, z in [
        (-3.5, 1.5),
        (4.5, -13.5),
        (-3.5, -32.5),
        (4.5, -50.5),
        (-3.66, -67.5),
        (3.8, -99.5),
        (17.4, -87.5),
        (-20.3, -87.5),
    ]:
        material, y = height(x, z)
        if material.startswith(("Court • staggered", "Avenue • Limestone", "Avenue • Walkway")):
            cover.place(x, y, z, u(0, tau))

    street_verges(directory, names, grass, herbs, fallen)
    all_patches.append(clipped_turf(survey, names))
    all_patches.extend(hummocks(survey, names))
    all_patches.extend(rooflines(source, names))
    with (directory / "details.bin").open("wb") as output:
        output.write(b"GRD2")
        output.write(struct.pack("<I", len(all_patches)))
        for patch in all_patches:
            patch.write(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campus", type=Path)
    args = parser.parse_args()
    with args.campus.open("rb") as source:
        layout(source, args.campus.resolve().parent)
