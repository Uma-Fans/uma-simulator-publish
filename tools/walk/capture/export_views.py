"""Read daytime marker cameras in the open Tracen Academy Blender scene."""

import json
import sys
from pathlib import Path

import bpy


def xyz(v):
    return [v.x, v.z, -v.y]


def camera_view(obj, scene):
    camera = obj.data
    # The camera's local axes are +X right, +Y up and -Z forward in both engines.
    transform = obj.matrix_world
    corners = camera.view_frame(scene=scene)
    factor = 1 if camera.type == "ORTHO" else camera.clip_start / abs(corners[0].z)
    width = max(v.x for v in corners) - min(v.x for v in corners)
    height = max(v.y for v in corners) - min(v.y for v in corners)
    assert abs(width / height - 2) < 1e-5
    return {
        "position": xyz(transform.translation),
        "axes": [xyz(row) for row in transform.to_3x3().col],
        "ortho": camera.type == "ORTHO",
        "near": camera.clip_start,
        "far": camera.clip_end,
        "height": height * factor,
        "offset": [sum(v[i] for v in corners) * 0.25 * factor for i in range(2)],
    }


scene = bpy.context.scene
views = {
    marker.name: camera_view(marker.camera, scene)
    for marker in scene.timeline_markers
    if marker.camera and marker.name == marker.camera.get("view")
}
destination = Path(sys.argv[sys.argv.index("--") + 1])
destination.write_text(json.dumps(views, indent=2) + "\n")
print(f"Exported {len(views)} cameras to {destination}")
