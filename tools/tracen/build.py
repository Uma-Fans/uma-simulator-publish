"""Build a self-contained Blender edition from empty data."""

import argparse
import importlib
import json
import runpy
import sys
import time
from math import radians
from pathlib import Path

import bpy
from mathutils import Vector

here = Path(__file__).resolve().parent
root = here.parents[1]
sys.path.insert(0, str(here))
STAGES = {
    "school": "teaching.school",
    "rooms": "teaching.rooms",
    "court": "grounds.court",
    "fountain": "grounds.fountain",
    "garden": "grounds.garden",
    "athletics": "sports.athletics",
    "districts": "grounds.districts",
    "residences": "lodgings.residences",
    "west": "pavilions.west",
    "horizon": "neighborhood.horizon",
    "commons": "dining.commons",
    "offices": "east_return.offices",
    "exchange": "teaching.exchange",
    "annex": "teaching.annex",
    "roofscape": "school_roofs.roofscape",
    "foodhall": "dining.foodhall",
    "promenade": "grounds.promenade",
    "south": "garden_walks.south",
    "coach": "grounds.coach",
    "arboretum": "grounds.arboretum",
    "foyer": "teaching.foyer",
}
args = argparse.ArgumentParser()
args.add_argument(
    "--parts",
    default=",".join(STAGES),
    help="Comma-separated assembly stages, in dependency order",
)
args.add_argument("--save", type=Path)
args.add_argument("--out", type=Path, default=root / "design/tracen-academy/renders")
args.add_argument("--views", default="")
args.add_argument("--samples", type=int, default=12)
args.add_argument("--width", type=int, default=1200)
args.add_argument("--gpu", action="store_true")
a = args.parse_args(sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else [])
parts = a.parts.split(",")
for part in parts:
    if part not in STAGES:
        args.error(f"Unknown stage {part!r}. Choose from {', '.join(STAGES)}")
bpy.ops.wm.read_factory_settings(use_empty=True)
from craft import Mesh, collection, mat, scene, srgb

scene.name = "Tracen Academy   •   Early summer"
scene.unit_settings.system = "METRIC"
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.max_bounces = 6
scene.cycles.transparent_max_bounces = 12
scene.cycles.use_denoising = True
scene.cycles.sample_clamp_indirect = 5
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = 0.025
scene.render.resolution_percentage = 100
scene.render.resolution_x, scene.render.resolution_y = 2240, 1120
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.view_settings.exposure = 0.35
scene.render.film_transparent = False
scene.render.use_file_extension = True
scene.render.fps = 24
scene.render.filepath = "//frames/"
scene.render.use_persistent_data = False
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.show_cavity = True
scene.display.shading.cavity_type = "BOTH"
scene.cycles.preview_samples = 18
scene.cycles.use_preview_denoising = True

rig = collection("00   /   Daylight and viewpoints")
camgroup = collection("Sightlines   /   camera studies", rig)
terrain = collection("01   /   Meadow")
grass = mat(
    "Lawn • midsummer", "518d34", 0.9, grain=1.8, other="96bf45", bump=0.029, floor=True
)
g = Mesh()
g.box(grass, 0, 115, -0.2, 2300, 2400, 0.4)
g.finish("Meadow   /   common datum", terrain)
# Clear blue sky, a broad cloud field and a separate diffuse light budget
scene.world = bpy.data.worlds.new("Summer   /   cloud bank")
world = scene.world
world.use_nodes = True
n = world.node_tree.nodes
link = world.node_tree.links.new
n.clear()


def wnode(k, x, y):
    o = n.new("ShaderNode" + k)
    o.location = (x, y)
    return o


def ramp(k, stops):
    r = k.color_ramp
    for i, (x, color) in enumerate(stops):
        e = r.elements[i] if i < 2 else r.elements.new(x)
        e.position = x
        e.color = srgb(color)
    return k


tc = wnode("TexCoord", -1120, 390)
sep = wnode("SeparateXYZ", -895, 535)
link(tc.outputs["Generated"], sep.inputs[0])
grad = ramp(
    wnode("ValToRGB", -616, 690),
    [(0, "e6f3ff"), (0.083, "7ed5ff"), (0.319, "1285dd"), (0.92, "174ea0")],
)
link(sep.outputs[2], grad.inputs[0])
scale = wnode("VectorMath", -895, 100)
scale.operation = "MULTIPLY"
scale.inputs[1].default_value = (2.5, 2.5, 6.7)
link(tc.outputs["Generated"], scale.inputs[0])
cloud = wnode("TexNoise", -681, 100)
cloud.inputs["Scale"].default_value = 1.7
cloud.inputs["Detail"].default_value = 7
cloud.inputs["Roughness"].default_value = 0.62
link(scale.outputs[0], cloud.inputs[0])
density = ramp(wnode("ValToRGB", -429, 143), [(0.509, "000000"), (0.602, "ffffff")])
link(cloud.outputs[0], density.inputs[0])
sky = wnode("MixRGB", -96, 450)
sky.inputs[2].default_value = srgb("fffefa")
link(density.outputs[0], sky.inputs[0])
link(grad.outputs[0], sky.inputs[1])
light = wnode("LightPath", -178, 897)
add = wnode("Math", 120, 879)
add.operation = "MAXIMUM"
link(light.outputs["Is Camera Ray"], add.inputs[0])
link(light.outputs["Is Glossy Ray"], add.inputs[1])
reflected = wnode("Background", 128, 438)
link(sky.outputs[0], reflected.inputs[0])
reflected.inputs[1].default_value = 1.34
ambient = wnode("Background", 140, 232)
ambient.inputs[0].default_value = (0.68, 0.838, 1, 1)
ambient.inputs[1].default_value = 0.69
mix = wnode("MixShader", 425, 380)
link(add.outputs[0], mix.inputs[0])
link(ambient.outputs[0], mix.inputs[1])
link(reflected.outputs[0], mix.inputs[2])
link(mix.outputs[0], wnode("OutputWorld", 680, 380).inputs[0])
sun_data = bpy.data.lights.new("Sun   /   front left", "SUN")
sun_data.color = (1, 0.918, 0.79)
sun_data.energy = 3.2
sun_data.angle = radians(1.45)
sun = bpy.data.objects.new("Sun   /   front left", sun_data)
rig.objects.link(sun)
sun.location = (-52, -53, 82)
sun.rotation_euler = Vector((0.52, 0.53, -0.82)).to_track_quat("-Z", "Y").to_euler()

sources = {}
for part in parts:
    t = time.monotonic()
    # Cache stages imported by later builders so they share the same scene data.
    sources[part] = (
        vars(importlib.import_module(STAGES[part]))
        if part in ("school", "rooms", "court", "commons")
        else runpy.run_module(STAGES[part], init_globals={"sources": sources})
    )
    print(
        "Built", part, round(time.monotonic() - t, 2), len(bpy.data.objects), flush=True
    )

if "south" in sources:
    scene["South garden walks"] = json.dumps(sources["south"]["PATHS"])

cameras = {}


def cam(key, title, pos, aim, lens=32, shift=0, ortho=None):
    title = f"{len(cameras) + 1:02d}   /   {title.split('/')[-1].strip()}"
    data = bpy.data.cameras.new(title)
    o = bpy.data.objects.new(title, data)
    camgroup.objects.link(o)
    data.lens = lens
    data.clip_start = 0.05
    data.clip_end = 3500
    data.shift_y = shift
    if ortho is not None:
        data.type = "ORTHO"
        data.ortho_scale = ortho
    # Keep the books on the selected desk legible while allowing the far wall to soften.
    aperture = {
        "desk": 3.5,
        "chair": 4.2,
        "notes": 12,
        "tea": 4.4,
        "study": 9,
        "trophies": 4.6,
        "notices": 7,
        "chalk": 6.4,
    }
    if key in aperture:
        data.dof.use_dof = True
        data.dof.focus_distance = (Vector(aim) - Vector(pos)).length
        data.dof.aperture_fstop = aperture[key]
        data.dof.aperture_blades = 8
    data.passepartout_alpha = 1.0
    o.location = pos
    o.rotation_euler = (Vector(aim) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    cameras[key] = o
    o["view"] = key


cam(
    "court",
    "01   /   Three Goddesses court",
    (-0.74, 62.7, 1.68),
    (-5.32, 113, 1.68),
    26.6,
    0.033,
)
cam(
    "tower", "02   /   Bell and crest", (-6.1, 63.7, 2.83), (0, 114, 3.17), 20.55, 0.135
)
cam(
    "avenue",
    "03   /   Beneath the zelkovas",
    (0, 4.7, 1.64),
    (15.6, 111, 1.64),
    30,
    0.022,
)
cam("gate", "04   /   Main gate", (10, -10, 1.55), (2.8, 0, 1.41), 26)
cam(
    "across",
    "05   /   Fountain from the east lawn",
    (14.6, 77.9, 1.68),
    (-4, 91.5, 2.19),
    29,
    0.076,
)
cam("figures", "06   /   Water bearers", (-2.8, 78.3, 1.75), (0, 87, 2.32), 31)
cam("aerial", "07   /   Academy precinct", (121, -69, 137), (0, 103, 0), 45, 0, 177)
cam(
    "campus",
    "08   /   The school and its grounds",
    (407, -426, 462),
    (0, 156, 0),
    45,
    0,
    820,
)
cam("plan", "09   /   Roof plan", (0, 124, 648), (0, 124, 0), 45, 0, 1208)
cam("entry", "10   /   Main doors", (2.65, 99, 1.68), (0, 112, 1.9), 26, 0.083)
cam("bell", "11   /   Belfry", (11, 88, 22.6), (0, 118, 24.56), 27)
cam("arcade", "12   /   East walk", (19, 80.5, 1.68), (18.6, 112, 1.85), 23, 0.042)
for mod in sources.values():
    for argspec in mod.get("STUDIES", []):
        cam(*argspec)
cam(
    "long-lens",
    "Fountain from the entrance arcade",
    (0.93, 61.78, 1.61),
    (-4.96, 112, 1.61),
    38,
    0.004,
)
cam(
    "grounds",
    "The campus from the south east",
    (590, -322, 405),
    (0, 134, 0),
    45,
    0,
    650,
)
if "rooms" in parts:
    cam(
        "desk",
        "Desk by the window",
        (11.789, 133.092, 1.152),
        (12.768, 131.59, 0.525),
        27.25,
    )
    cam(
        "notes",
        "The geometry notebook",
        (12.464, 131.83, 1.501),
        (12.924, 131.62, 0.865),
        45,
    )
    cam(
        "board",
        "Notices and trophies",
        (11.893, 127.385, 1.972),
        (6.6, 127.56, 2.101),
        16.95,
    )
    cam("lesson", "A seat in class", (12.56, 128.49, 1.33), (18.4, 127.749, 1.838), 23)
    cam(
        "chair",
        "Bentwood and pressed steel",
        (14.052, 130.29, 1.074),
        (12.71, 131.537, 0.474),
        26,
    )
    cam(
        "stacks",
        "Among the stacks",
        (-0.201, 140.03, 1.502),
        (-2.28, 145.44, 1.414),
        31,
    )
    if "offices" in parts:
        cam(
            "tea",
            "Council tea service",
            (50.823, 97.77, 5.852),
            (49.587, 99.68, 5.367),
            31,
            0.038,
        )
    cam(
        "study",
        "Library herbarium",
        (-1.26, 135.191, 1.392),
        (-1.132, 135.818, 0.931),
        42,
    )
    cam(
        "notices",
        "School circulars",
        (8.479, 125.67, 2.425),
        (6.624, 126.219, 2.332),
        26,
    )
    cam(
        "trophies",
        "The prize cabinet",
        (9.17, 130.762, 1.79),
        (6.833, 131.33, 1.627),
        22,
    )
    cam(
        "chalk",
        "Between lessons",
        (7.174, 129.798, 1.867),
        (6.738, 129.351, 1.663),
        20.4,
    )
# Keep the original 84 timeline positions stable while adding new room and street views.
for module in sources.values():
    for spec in module.get("DISTRICT_VIEWS", []):
        key = spec[0]
        if key in cameras:
            raise ValueError("Duplicate view: " + key)
        cam(*spec)
        cameras[key]["district_view"] = True
        ref = module.get("DISTRICT_REFS", {}).get(key)
        if ref:
            if not (root / "design/tracen-academy/reference-images" / ref).is_file():
                raise FileNotFoundError(ref)
            cameras[key]["reference"] = ref
# These extra inspection views are outside the original timeline ranges.
for key, title, pos, aim, lens, target in [
    (
        "oak",
        "Oak slats and cast feet",
        (4.715, 67.725, 0.846),
        (5.53, 68.477, 0.476),
        42,
        "court",
    ),
    (
        "bond",
        "Honey brick and limestone",
        (25.865, 114.672, 5.593),
        (25.062, 116, 5.263),
        47,
        "school",
    ),
    (
        "hardware",
        "Satin nickel and lacquer",
        (12.347, 130.711, 0.88),
        (12.89, 131.251, 0.768),
        56,
        "rooms",
    ),
    (
        "spillway",
        "The fountain in motion",
        (-2.652, 79.122, 1.325),
        (0, 87, 2.305),
        28,
        "fountain",
    ),
    (
        "cascade",
        "Over the weir",
        (-1.75, 83.666, 0.696),
        (0.07, 85.64, 0.748),
        39,
        "fountain",
    ),
    (
        "pond-flow",
        "Drift under the lily bridge",
        (50.08, 22.96, 0.855),
        (45.493, 26.613, 0.316),
        35,
        "arboretum",
    ),
    (
        "lane-flow",
        "Lane ropes and the tiled pool",
        (136.867, 45.006, 2.751),
        (139.832, 47.838, 1.407),
        27,
        "athletics",
    ),
]:
    if target in parts:
        cam(key, title, pos, aim, lens)
        cameras[key]["detail_view"] = True
        if key in ("hardware", "bond", "oak"):
            lens_settings = cameras[key].data.dof
            lens_settings.use_dof = True
            lens_settings.focus_distance = (Vector(aim) - Vector(pos)).length
            lens_settings.aperture_fstop = 7.1
            lens_settings.aperture_blades = 8

# Keep the original camera names and ordinal numbers stable.
for spec in sources.get("horizon", {}).get("STREET_VIEWS", []):
    key = spec[0]
    if key in cameras:
        raise ValueError("Duplicate street view " + key)
    cam(*spec)
    cameras[key]["street_view"] = True

import finishes
import junctions
import lookbook
import water
from contacts import (
    arch_contacts,
    bookshell,
    contact_mesh,
    fixture_contacts,
    panel_contacts,
)
from lodgings.contacts import cabinet_shell, room_shell, stair_shell, window_shell
from sports.light_contacts import light_shell

water.install()
finishes.apply()
scene["Material junctions"] = junctions.adjust()
contact_mesh.install(
    [o for o in scene.objects if o.type == "MESH" and o.data.get("closed_bay")],
    arch_contacts.school_bay,
    "Closed bay",
)
for tag, profile in (
    ("Maple floors, switchbacks", stair_shell),
    ("Laundry   /   four drums", cabinet_shell),
    ("Tea kitchen   /   hob", cabinet_shell),
    ("Watercolours and window shelves", cabinet_shell),
    ("Reception   /   individual mailboxes", cabinet_shell),
    ("Single   /   Botany", room_shell),
    ("Single   /   Art", room_shell),
    ("Twin   /   gallery rooms", room_shell),
    ("Natatorium • arched sidelights", arch_contacts.sports_window),
    ("Rehearsal • shallow fanlights", arch_contacts.sports_window),
    ("Rehearsal • ground floor fanlights", arch_contacts.sports_window),
    ("Gallery • arched lights", arch_contacts.sports_window),
    ("Bindings   /   shelf pair", bookshell.shell),
    ("Stacks   /   double bay in ash", panel_contacts.case),
    ("Writing desk", panel_contacts.desk),
    ("Trainer   /   parquet diamonds", panel_contacts.parquet),
    ("Shopping lane   /   tiled arcade", panel_contacts.pavement),
    ("Operable bays, glazing and cornices", window_shell),
    ("Floodlights • 3 by 7 reflectors", light_shell),
):
    contact_mesh.install([o for o in scene.objects if tag in o.name], profile, tag)

fixture_contacts.install(scene)
views = lookbook.install(cameras, rig, sun, ambient, reflected, grad, sky)
scene["Source"] = "New metric study from the supplied Tracen Academy images"
scene["Scale"] = "1 unit = 1 m   /   +Y into campus, Z up"
scene["Viewpoints"] = (
    "Use the View menu or select a camera in 00 / Daylight and viewpoints and press Ctrl Numpad 0"
)
for scr in bpy.data.screens:
    for area in scr.areas:
        if area.type == "TEXT_EDITOR":
            area.spaces.active.text = bpy.data.texts.get(
                "START HERE   •   Tracen Academy"
            )
        if area.type == "VIEW_3D":
            sp = area.spaces.active
            sp.clip_end = 3400
            sp.overlay.show_overlays = False
            sp.region_3d.view_perspective = "CAMERA"
            sp.region_3d.view_camera_zoom = 10
            sp.shading.type = "SOLID"
            sp.shading.color_type = "MATERIAL"
            sp.shading.light = "STUDIO"
            sp.shading.show_cavity = True
            sp.shading.cavity_type = "WORLD"
            sp.shading.studiolight_rotate_z = 0.35
            sp.shading.use_world_space_lighting = True
bpy.context.view_layer.update()
if a.save:
    a.save.parent.mkdir(exist_ok=True, parents=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(a.save.resolve()), compress=True)
if a.gpu:
    p = bpy.context.preferences.addons["cycles"].preferences
    p.compute_device_type = "METAL"
    p.refresh_devices()
    for dev in p.devices:
        dev.use = dev.type == "METAL"
    scene.cycles.device = "GPU"
scene.cycles.samples = a.samples
scene.render.resolution_x = a.width
scene.render.resolution_y = a.width // 2
a.out.mkdir(exist_ok=True, parents=True)
for view in filter(None, a.views.split(",")):
    scene.frame_set(views[view])
    scene.render.filepath = str((a.out / (view + ".png")).resolve())
    bpy.ops.render.render(write_still=True)
