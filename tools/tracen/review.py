"""Inspect a reopened .blend and optionally render saved camera markers in Cycles."""

import argparse
import json
import sys
from pathlib import Path

import bpy
import numpy as np

parser = argparse.ArgumentParser()
parser.add_argument("--out", type=Path)
parser.add_argument("--views", default="")
parser.add_argument("--water-film", action="store_true", help="Render the first three seconds of each water study")
parser.add_argument("--width", type=int, default=1520)
parser.add_argument("--samples", type=int, default=20)
parser.add_argument("--large", default="", help="Comma-separated views to render at 2240 px and 36 samples")
parser.add_argument("--gpu", action="store_true")
parser.add_argument("--index", type=Path)
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else [])
data = bpy.data
scene = bpy.context.scene
markers = sorted(scene.timeline_markers, key=lambda m: m.frame)
assert not data.libraries, "Unexpected external Blender library"
unpacked = [p for p in bpy.utils.blend_paths(absolute=True, packed=False) if p and p != "<builtin>"]
if unpacked:
    print("Linked file paths:", unpacked)
assert all(Path(p).is_file() for p in unpacked)
bad = []
for m in data.meshes:
    coords = np.empty(len(m.vertices) * 3, dtype=np.float32)
    m.vertices.foreach_get("co", coords)
    if not len(coords) or not np.isfinite(coords).all():
        bad.append((m.name, "coordinates"))
    temp = m.copy()
    if temp.validate(verbose=False):
        bad.append((m.name, "invalid mesh"))
    data.meshes.remove(temp)
assert not bad, bad
assert scene.unit_settings.system == "METRIC" and scene.unit_settings.scale_length == 1
assert len(markers) > 0 and all(m.camera is not None for m in markers)
by_name = {m.name: m for m in markers}
initial = scene.frame_current
for marker in markers:
    scene.frame_set(marker.frame)
    assert scene.camera == marker.camera, (marker.name, scene.camera.name)
scene.frame_set(initial)
summary = {
    "blender": bpy.app.version_string,
    "scene": scene.name,
    "objects": len(scene.objects),
    "unique_meshes": len(data.meshes),
    "base_faces": sum(len(m.polygons) for m in data.meshes),
    "placed_faces_before_modifiers": sum(len(o.data.polygons) for o in scene.objects if o.type == "MESH"),
    "lights": len(data.lights),
    "materials": len(data.materials),
    "collections": len(data.collections),
    "cameras": len(data.cameras),
    "unpacked": unpacked,
    "references": {
        m.name: m.camera["reference"]
        for m in markers
        if "reference" in m.camera and not m.name.startswith(("night-", "sunset-"))
    },
    "sights": {m.name: [m.frame, m.camera.name] for m in markers},
}
print(json.dumps(summary, ensure_ascii=False), flush=True)
if args.index:
    args.index.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
if args.gpu:
    pref = bpy.context.preferences.addons["cycles"].preferences
    pref.compute_device_type = "METAL"
    pref.refresh_devices()
    for dev in pref.devices:
        dev.use = dev.type == "METAL"
    scene.cycles.device = "GPU"
if args.water_film:
    if not args.out or args.views:
        parser.error("For --water-film use a separate --out directory and omit --views")
    args.out.mkdir(exist_ok=True, parents=True)
    scene.render.use_persistent_data = True
    scene.cycles.samples = args.samples
    scene.cycles.use_animated_seed = False
    scene.cycles.max_bounces = 5
    scene.render.resolution_x = args.width
    scene.render.resolution_y = args.width // 2
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 98
    scene.render.use_overwrite = False
    # Limit this preview to the court, pond and pool neighbourhoods. These
    # changes live only in this background process and never reach the .blend.
    focus = np.array([[0, 87], [46, 27], [138, 47]])
    for obj in scene.objects:
        if obj.type not in {"MESH", "FONT", "CURVE"} or obj.hide_render:
            continue
        transform = np.asarray(obj.matrix_world)
        bounds = np.asarray(obj.bound_box) @ transform[:2, :3].T + transform[:2, 3]
        nearest = np.clip(focus, bounds.min(0), bounds.max(0))
        if (np.linalg.norm(focus - nearest, axis=1) > [83, 63, 49]).all():
            obj.hide_render = True
    scene.render.filepath = str(args.out.resolve() / "####")
    for name in ("spillway", "cascade", "pond-flow", "lane-flow"):
        scene.frame_start = by_name[name].frame
        scene.frame_end = scene.frame_start + 3 * scene.render.fps - 1
        bpy.ops.render.render(animation=True)
elif args.views:
    assert args.out, "Supply a path for the review images with --out"
    args.out.mkdir(exist_ok=True, parents=True)
    scene.render.use_persistent_data = True
    large = set(args.large.split(","))
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 96
    for name in by_name if args.views == "all" else args.views.split(","):
        scene.cycles.samples = 36 if name in large else args.samples
        scene.render.resolution_x = 2240 if name in large else args.width
        scene.render.resolution_y = scene.render.resolution_x // 2
        scene.frame_set(by_name[name].frame)
        scene.render.filepath = str((args.out / (name + ".jpg")).resolve())
        bpy.ops.render.render(write_still=True)
