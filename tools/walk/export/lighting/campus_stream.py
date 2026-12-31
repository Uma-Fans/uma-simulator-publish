"""Read the TAC5 exporter stream for offline lighting and landscape passes."""

import json
import struct

import numpy as np


def integer(source):
    return struct.unpack("<I", source.read(4))[0]


def block(source):
    return source.read(integer(source))


def header(source):
    if source.read(4) != b"TAC5":
        raise ValueError("Re-export the campus before baking.")
    names = json.loads(block(source))
    table = np.frombuffer(block(source), np.float32).reshape(len(names), -1, 4)
    source.seek(integer(source), 1)  # water animation
    return names, table, json.loads(block(source))


def opaque_surfaces(source):
    """Yield full-resolution opaque geometry, independent of visual detail."""
    for _ in range(integer(source)):
        labels = json.loads(block(source))
        transforms = np.frombuffer(block(source), np.float32).reshape(-1, 4, 3)
        for _ in range(2):
            source.seek(integer(source), 1)  # collision, occlusion
        for glass in (False, True):
            vertices = np.frombuffer(block(source), np.float32).reshape(-1, 3)
            if not len(vertices):
                continue
            source.seek(integer(source), 1)  # normals
            uv = np.frombuffer(block(source), np.float32).reshape(-1, 2)
            faces = np.frombuffer(block(source), np.uint32).reshape(-1, 3)
            source.seek(integer(source), 1)  # wind and leaf coordinates
            for _ in range(integer(source)):
                source.seek(4, 1)
                source.seek(integer(source), 1)
            if not glass and not uv[0, 1]:
                yield labels, transforms, vertices, uv, faces
    if source.read(1):
        raise ValueError("Unexpected trailing data in campus stream")
