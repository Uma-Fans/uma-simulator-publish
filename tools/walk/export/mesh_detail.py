"""Screen-space LODs for the walk. The first index buffer retains source triangle order."""

import os
import struct
from ctypes import CDLL, c_float, c_size_t, c_uint, c_void_p
from functools import cache

import numpy as np
from summer_materials import vegetation_uv


@cache
def _optimizer():
    # Use the same meshoptimizer distributed with Blender 5.3. No addon or
    # dependency in the game. Override the path on non-macOS workstations.
    lib = CDLL(
        os.getenv("MESHOPTIMIZER", "/Applications/Blender.app/Contents/Resources/lib/libmeshoptimizer.dylib")
    )
    p, n = c_void_p, c_size_t
    lib.meshopt_generateVertexRemap.argtypes = (p, p, n, p, n, n)
    lib.meshopt_generateVertexRemap.restype = n
    lib.meshopt_simplifyWithAttributes.argtypes = (p, p, n, p, n, n, p, n, p, n, p, n, c_float, c_uint, p)
    lib.meshopt_simplifyWithAttributes.restype = n
    lib.meshopt_simplifyPrune.argtypes = (p, p, n, p, n, n, c_float)
    lib.meshopt_simplifyPrune.restype = n
    return lib


def _remap(data):
    ids = np.empty(len(data), dtype=np.uint32)
    size = _optimizer().meshopt_generateVertexRemap(
        ids.ctypes.data, None, len(data), data.ctypes.data, len(data), data.strides[0]
    )
    representatives = np.empty(size, dtype=np.uint32)
    representatives[ids] = np.arange(len(data), dtype=np.uint32)
    return ids, representatives


def _parts(xyz, normals, uv, triangles):
    # Never join different materials. A face may have three different normals
    # but must always have one and the same flat material ID in UV.x.
    rows = uv[triangles[:, 0], 0].astype(np.int32)
    order = rows.argsort(kind="stable")
    for indices in np.split(triangles[order], np.flatnonzero(np.diff(rows[order])) + 1):
        if len(indices) < 20:
            yield None, None, None, indices
            continue
        originals, faces = np.unique(indices.ravel(), return_inverse=True)
        yield xyz[originals], normals[originals], originals, faces.astype(np.uint32).reshape(-1, 3)


def _decimate(points, normals, source, faces, ratio, error, weight, prune):
    if points is None:
        return faces
    optimizer = _optimizer()
    # Drop small disconnected fittings before reducing entire city blocks.
    # Retain full silhouettes and leave all source vertices untouched.
    result = np.empty_like(faces)
    if prune:
        extent = max(0.001, float(np.ptp(points, axis=0).max()))
        count = optimizer.meshopt_simplifyPrune(
            result.ctypes.data,
            faces.ctypes.data,
            faces.size,
            points.ctypes.data,
            len(points),
            12,
            min(0.95, prune / extent),
        )
        if not count:
            return result[:0]
        faces = result[: count // 3].copy()
    target = max(3, round(len(faces) * ratio) * 3)
    # Retain the original split normals. Position-only welding used to round
    # the limestone piers and twist the highlights across neighbouring walls.
    weights = np.full(3, weight, np.float32)
    absolute_prune_permissive = 4 | 8 | 32
    count = optimizer.meshopt_simplifyWithAttributes(
        result.ctypes.data,
        faces.ctypes.data,
        faces.size,
        points.ctypes.data,
        len(points),
        12,
        normals.ctypes.data,
        12,
        weights.ctypes.data,
        3,
        None,
        target,
        error,
        absolute_prune_permissive,
        None,
    )
    return source[result[: count // 3]]


def _crowns(xyz, uv, leaves, level):
    # Approximate each spray with an irregular octahedron whose six tips are
    # actual leaf vertices. Independent decimation of tiny leaves loses canopy
    # area and makes the sunlit silhouette flash as the tree changes LOD.
    hero = len(leaves) == 115200
    clusters = (1200 if hero else 720, 240, 60)[level]
    indices = leaves.reshape(clusters, -1)
    rows = uv[indices, 0].astype(np.int32)
    bins = np.arange(rows.min(), rows.max() + 1)
    dominant = bins[np.argmax(np.stack([(rows == i).sum(1) for i in bins]), axis=0)]
    box = xyz[indices]
    valid = rows == dominant[:, None]
    # Rotate the sampling axes so the crown does not become a regular lattice.
    frame = np.array([[0.8, 0.60, 0.0], [-0.48, 0.64, 0.6], [0.36, -0.48, 0.80]], np.float32)
    axes = box @ frame.T
    tips = np.concatenate(
        (
            np.argmax(np.where(valid[..., None], axes, -np.inf), axis=1),
            np.argmin(np.where(valid[..., None], axes, np.inf), axis=1),
        ),
        axis=1,
    )
    v = np.take_along_axis(indices, tips, axis=1)
    triangles = v[
        :, [[0, 1, 2], [1, 3, 2], [3, 4, 2], [4, 0, 2], [1, 0, 5], [3, 1, 5], [4, 3, 5], [0, 4, 5]]
    ].reshape(-1, 3)
    a, b, c = triangles.T
    return triangles[(a != b) & (b != c) & (a != c)]


def _lods(label, xyz, normals, uv, faces, wind):
    if len(faces) < 96 or uv[0, 1] != 0:
        return
    last = len(faces)
    leaves = None
    if label.startswith("Zelkova"):
        leaf = wind[faces[:, 0], 0] >= 3.0
        leaves = faces[leaf]
        faces = faces[~leaf]
    if label.startswith(("Rusticated pier", "Cloister arch", "Avenue portal")):
        return  # A small number of silhouette-critical mouldings along the main view.
    parts = list(_parts(xyz, normals, uv, faces))
    distant = label.startswith(("Residential block", "Garden lane", "Station quarter", "Pocket woodland"))
    # At 58 degrees vertically and 720 pixels, the focal length is 650 pixels.
    levels = [(25.0, 0.23, 0.033, 0.13), (75.0, 0.055, 0.10, 0.08), (200.0, 0.014, 0.27, 0.05)]
    for index, (distance, ratio, error, weight) in enumerate(levels):
        prune = (0.037, 0.14, 0.41)[index] if distant else 0.0
        pieces = [_decimate(*part, ratio, error, weight, prune) for part in parts]
        if leaves is not None:
            pieces.append(_crowns(xyz, uv, leaves, index))
        reduced = np.concatenate(pieces)
        if 0 < len(reduced) < last * 0.94:
            yield distance / 650.0, reduced
            last = len(reduced)


def write_surface(out, label, points, normals, uv, indices, table):
    # Shared corners cut depth and shadow bandwidth. Preserve hard normals,
    # per-face material IDs, animation keys and the order used by door splits.
    wind = vegetation_uv(label, points, uv, indices.reshape(-1, 3), table)
    fields = [points, normals, uv]
    if len(wind):
        fields.append(wind)
    data = np.ascontiguousarray(np.column_stack(fields), dtype=np.float32)
    remap, kept = _remap(data)
    xyz = points[kept]
    faces = remap[indices].reshape(-1, 3)
    if len(wind):
        wind = wind[kept]
    for array in (xyz, normals[kept], uv[kept], faces, wind):
        out.write(struct.pack("<I", array.nbytes))
        out.write(array.tobytes())
    levels = list(_lods(label, xyz, normals[kept], uv[kept], faces, wind))
    out.write(struct.pack("<I", len(levels)))
    for edge, level in levels:
        out.write(struct.pack("<fI", edge, level.nbytes))
        out.write(level.tobytes())
    return [len(faces)] + [len(level) for _, level in levels]
