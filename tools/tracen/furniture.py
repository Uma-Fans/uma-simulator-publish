"""Create the small, independent teaching furniture library from the finished campus.

Use Blender in background mode with --source and --save after --. Each
collection contains the actual editable meshes in a common studio, with
its own insertion point on the floor. Display plinths and cameras stay out
of the marked assets.
"""

import argparse
import sys
import tempfile
from math import cos, pi, sin
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

parser = argparse.ArgumentParser()
parser.add_argument("--source", type=Path, required=True)
parser.add_argument("--save", type=Path, required=True)
parser.add_argument("--out", type=Path)
parser.add_argument("--previews", action="store_true")
parser.add_argument("--campus-pieces", action="store_true", help="The cross-campus prop collection")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1 :])
assert args.save.resolve() != args.source.resolve()
# Work in a disposable background session. Reading the native IDs preserves
# parent transforms while avoiding an appended asset's source-file metadata.
if not bpy.app.background:
    raise RuntimeError("Run this tool in a separate background Blender process")
bpy.ops.wm.open_mainfile(filepath=str(args.source.resolve()))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import pieces

campus = bpy.context.scene
chosen = pieces.subjects() if args.campus_pieces else []
bpy.context.window.scene = bpy.data.scenes.new("Furniture")
bpy.data.scenes.remove(campus)
homeroom = bpy.data.collections["Classroom 1A"]
library = bpy.data.collections["06   /   Reading rooms and stacks"]
for coll in list(bpy.data.collections):
    if coll not in (homeroom, library):
        bpy.data.collections.remove(coll)
for text in list(bpy.data.texts):
    bpy.data.texts.remove(text)
from craft import Mesh, collection, lamp, mat, scene

scene.name = "Tracen Academy   /   Furniture studies"
scene.unit_settings.system = "METRIC"
scene.render.engine = "CYCLES"
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 5
scene.cycles.samples = 48
scene.render.resolution_x = 1800
scene.render.resolution_y = 1200
scene.render.resolution_percentage = 100
scene.view_settings.look = "AgX - Medium High Contrast"
scene.world = bpy.data.worlds.new("Diffused skylight")
scene.world.color = (0.314, 0.354, 0.413)
studio = collection("00    /    Studio lighting and backdrops")
matte = mat("Atelier   /   warm grey paper", "c6c2bc", 0.78, grain=220, other="cccbc7", bump=0.00006)
plaster = mat("Atelier   /   limewash", "ebe3d4", 0.82, grain=6, other="eee8db", bump=0.00088)
trim = mat("Atelier   /   oak base", "8d6444", 0.46)
subjects = []


def exhibit(label, things, origin, rot=0):
    """Locate all parts relative to one mounting point, preserving parented props."""
    centre = Vector((0, len(subjects) * (340 if args.campus_pieces else 46), 0))
    module = collection(label)
    module.instance_offset = centre
    transform = (
        Matrix.Translation(centre) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Translation(-Vector(origin))
    )
    for obj in things:
        module.objects.link(obj)
        if not obj.parent:
            obj.location = transform @ obj.location
            obj.rotation_euler.z += rot
    assert len(module.objects) > 0
    module.asset_mark()
    module.asset_data.description = (
        "Tracen Academy • " + label.split(" / ")[-1].strip() + ". Metric, editable, floor origin."
    )
    module.asset_data.tags.new("School")
    subjects.append(module)
    return centre


def set_lights(p, sign, scale, wall=None):
    # Cameras point along the X axis. A rolled infinity cove removes the horizon.
    g = Mesh()
    if wall is None:
        profile = [(2 + 1.39 * sin(i * pi / 36), 1.39 * (1 - cos(i * pi / 36))) for i in range(19)] + [
            (3.39, 11)
        ]
        # A close camera can sit outside a double-sided sweep for the hand-sized pieces.
        profile = ([(-9, 0)] if args.campus_pieces else [(-x, z) for x, z in reversed(profile)]) + profile
        width = max(22, 9 * scale) if args.campus_pieces else 22
        vs = [(sign * x * scale, t, z * scale) for x, z in profile for t in [-width, width]]
        quads = [(k, k + 2, k + 3, k + 1) for k in range(0, len(vs) - 2, 2)]
        g.add(matte, vs, [f if sign == 1 else f[::-1] for f in quads], True)
    else:
        g.box(matte, 0, 0, -0.04, 32, 28, 0.08)
        g.box(plaster, wall + sign * 0.05, 0, 4.5, 0.1, 28, 9)
        g.box(trim, wall - sign * 0.027, 0, 0.073, 0.054, 28, 0.146)
    g.finish("Backdrop", studio, p)
    for pos, watts, tint, size in [
        ((-1.6, 1.155, 2.41), 127, (1, 0.898, 0.793), 1.57),
        ((-0.64, -2.16, 1.79), 69, (0.68, 0.848, 1), 2.49),
        ((1.38 if wall is None else -0.51, -0.62, 2.51), 89, (1, 0.97, 0.907), 1.78),
    ]:
        xyz = Vector((pos[0] * sign, pos[1], pos[2])) * scale
        light = lamp("Softbox", studio, p + xyz, watts * scale**2, 0, tint, size * scale, "AREA")
        light.rotation_euler = (Vector((0, 0, 0.53 * scale)) - xyz).to_track_quat("-Z", "Y").to_euler()


views = []


def camera(pos, target, lens, key):
    item = subjects[-1]
    data = bpy.data.cameras.new(key)
    data.lens = lens
    data.passepartout_alpha = 1
    obj = bpy.data.objects.new(key, data)
    studio.objects.link(obj)
    obj.location = item.instance_offset + Vector(pos)
    obj.rotation_euler = (Vector(target) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    obj["view"] = key
    marker = scene.timeline_markers.new(key, frame=1 + len(views))
    marker.camera = obj
    views.append((key, item))


if args.campus_pieces:
    scene.name = "Tracen Academy    /    Campus pieces"
    pieces.display(chosen, exhibit, set_lights, camera)
else:
    p = exhibit(
        "01 / Window seat",
        [o for o in homeroom.objects if o.name.startswith("1A · 24")],
        (12.96, 131.63, 0.12),
        0.019,
    )
    set_lights(p, 1, 1)
    camera((-1.666, 1.593, 1.23), (-0.286, 0.018, 0.399), 38.5, "window-seat")
    camera((1.344, 1.786, 1.026), (-0.287, 0.006, 0.371), 40.2, "steel-and-maple")
    p = exhibit(
        "02 / Teacher desk",
        [o for o in homeroom.objects if "Teacher desk" in o.name or "Attendance book" in o.name],
        (16.775, 127.55, 0.12),
    )
    set_lights(p, -1, 1.17)
    camera((2.638, 1.638, 1.528), (0, 0, 0.434), 43, "lectern")
    p = exhibit(
        "03 / Lesson board",
        [
            o
            for o in homeroom.objects
            if any(
                tag in o.name for tag in ("Chalkboard and tray", "Classroom clock", "Lesson in progress")
            )
        ],
        (18.231, 127.55, 0.12),
    )
    set_lights(p, 1, 2.85, 0.01)
    camera((-8.14, -1.67, 2.662), (0, 0, 2.166), 39, "geometry")
    rear = [o for o in homeroom.objects if o.name.startswith("1A   /   ")]
    p = exhibit("04 / Display wall", rear, (6.563, 127.55, 0.12))
    set_lights(p, -1, 3.17, -0.056)
    camera((11.936, -2.65, 3.728), (0.185, 0, 1.796), 34, "display")
    camera((3.573, 2.894, 1.451), (0.32, 3.742, 1.135), 29.1, "cabinet")
    p = exhibit(
        "05 / Reading table",
        [
            o
            for o in library.objects
            if o.name.startswith(("Study", "Reader’s"))
            and abs(o.location.y - 136.174) < 1.411
            and abs(o.location.x + 2.26) < 1.77
            and o.location.z < 2
        ],
        (-2.26, 136.174, 0.12),
        pi / 2,
    )
    set_lights(p, -1, 2.16)
    camera((6.085, -3.931, 2.704), (0, 0, 0.431), 47.5, "reading-table")
    p = exhibit(
        "06 / Bookcase",
        [
            o
            for o in library.objects
            if abs(o.location.y - 145.33) < 0.01
            and abs(o.location.x + 2.329) < 0.701
            and o.location.z < 2.5
        ],
        (-2.329, 145.33, 0.12),
        pi / 2,
    )
    set_lights(p, -1, 1.93)
    camera((5.45, 1.66, 2.295), (0.05, 0, 1.162), 47, "bookcase")
    assert [len(c.objects) for c in subjects] == [5, 2, 3, 20, 10, 8]
for c in (homeroom, library):
    bpy.data.collections.remove(c)
bpy.data.orphans_purge(do_recursive=True)
assert not bpy.data.libraries
scene.frame_start = 1
scene.frame_end = len(views)
scene.frame_set(1)
scene.camera = scene.timeline_markers[views[0][0]].camera
intro = bpy.data.texts.new("START HERE   /   Furniture")
title = "Campus pieces" if args.campus_pieces else "Teaching furniture"
intro.write(
    "TRACEN   /   " + title + "\n\nUse the frame numbers for still views. F12 renders the current camera.\n"
)
intro.write(f"The {len(subjects)} numbered collections are assets with floor-level insertion points.\n")
intro.write("In another Blender scene use File > Append > " + title + ".blend > Collection.\n")
intro.write("Choose a numbered group and enable Instance Collections to use its insertion point.\n")
intro.write("This study is independent. Changes in this file stay here.\n\n")
for i, (key, coll) in enumerate(views, 1):
    intro.write(f"{i:02}   {key:24}   {coll.name}\n")
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "TEXT_EDITOR":
            area.spaces.active.text = intro
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.region_3d.view_perspective = "CAMERA"
            space.region_3d.view_camera_zoom = 8
            space.overlay.show_overlays = False
            space.shading.type = "SOLID"
            space.shading.color_type = "MATERIAL"
            space.shading.show_cavity = True
            space.shading.cavity_type = "WORLD"
            space.clip_end = 8600 if args.campus_pieces else 800
bpy.context.view_layer.update()
if args.previews or args.out:
    scene.render.use_persistent_data = True
    with tempfile.TemporaryDirectory() as tmp:
        folder = args.out or Path(tmp)
        folder.mkdir(exist_ok=True, parents=True)
        scene.render.resolution_x, scene.render.resolution_y = (
            ((480, 320) if args.campus_pieces else (900, 600)) if args.out else (384, 256)
        )
        scene.cycles.samples = 12
        for i, (key, coll) in enumerate(views, 1):
            scene.frame_set(i)
            path = folder / (key + ".png")
            scene.render.filepath = str(path.resolve())
            bpy.ops.render.render(write_still=True)
            if args.previews and (i == 1 or coll != views[i - 2][1]):
                with bpy.context.temp_override(id=coll):
                    bpy.ops.ed.lib_id_load_custom_preview(filepath=str(path.resolve()))
        scene.frame_set(1)
        scene.render.resolution_x, scene.render.resolution_y = 1800, 1200
        scene.render.filepath = "//"
        scene.render.use_persistent_data = False
        scene.cycles.samples = 48
args.save.parent.mkdir(parents=True, exist_ok=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(args.save.resolve()), compress=True)
