"""将单文件 art/campus/campus.blend 一次性拆分为 10 个独立可编辑分块与共享库（art/campus/sections/）。

通过相对库链接汇总到 assembly.blend，并在拆分前后校验全场景对象总数与世界变换矩阵零偏差。
"""
from collections import defaultdict
from pathlib import Path

import bpy
from mathutils import Vector

REPO_ROOT = Path(__file__).resolve().parents[2]
CAMPUS_DIR = REPO_ROOT / "art" / "campus"
OUTPUT = CAMPUS_DIR / "sections"
# Keep the site-wide review cameras, sun and spawn markers in the assembly.
SECTIONS = {
    "entrance": ["gate_avenue", "fountain_court"],
    "academy": ["academy_frontage"],
    "west": ["west_academic_quadrangle", "the_alley", "stump_courtyard",
             "west_campus_pavilions", "west_playing_field"],
    "sports": ["sports_hall", "gym_and_courts", "dining_and_shops", "outdoor_amphitheatre"],
    "residences": ["dorm_blocks"],
    "course": ["training_path", "training_oval", "racecourse_stands"],
    "landscape": ["campus_grounds"],
    "grass": ["Grass detail"],
    "interiors": ["Furnished campus rooms and circulation",
                  "Connected interiors · thresholds and fittings", "Room access markers"],
    "lighting": ["Lighting from visible fixtures"],
}


# Blender look-at points and orbit distances in campus metres.
VIEWS = {
    "entrance": ((0, 31, 5), 61),
    "academy": ((0, 62, 6), 57),
    "west": ((-56, 48, 4), 100),
    "sports": ((63, 36, 4), 88),
    "residences": ((0, -53, 3), 76),
    "course": ((4, 151, 3), 145),
    "landscape": ((0, 72, 0), 270),
    "grass": ((0, 42, 0), 75),
    "interiors": ((-12, 51, 4), 110),
    "lighting": ((0, 42, 4), 150),
}


def frame_section(path, target, distance):
    # A raw library write has no workspace. Save a regular Blender file so
    # opening the district starts at its buildings rather than at the gate.
    bpy.ops.wm.open_mainfile(filepath=str(path), load_ui=False)
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            space = area.spaces.active
            space.clip_end = 2000
            space.shading.type = 'SOLID'
            space.shading.color_type = 'MATERIAL'
            space.overlay.show_overlays = True
            view = space.region_3d
            view.view_perspective = 'PERSP'
            view.view_rotation = Vector((-0.45, 1, -0.8)).to_track_quat('-Z', 'Y')
            view.view_location = target
            view.view_distance = distance
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True)


def write_library(path, ids):
    bpy.data.libraries.write(str(path), ids, path_remap="RELATIVE_ALL", fake_user=True, compress=True)


def share_data(groups):
    # Store local materials and repeated models only once across the new files.
    # kit.blend dependencies remain linked to the existing kit.
    owners = defaultdict(set)
    for slug, roots in groups.items():
        for root in roots:
            for obj in root.all_objects:
                for data in (obj.data, obj.instance_collection):
                    if data and not data.library:
                        owners[data].add(slug)
    shared = {data for data, names in owners.items() if len(names) > 1}
    shared.update(m for m in bpy.data.materials if not m.library)
    shared.update(n for n in bpy.data.node_groups if not n.library)
    path = OUTPUT / "shared.blend"
    write_library(path, shared)
    by_type = defaultdict(dict)
    for item in shared:
        by_type[item.id_type][item.name] = item
    keys = {"MESH": "meshes", "MATERIAL": "materials", "NODETREE": "node_groups",
            "COLLECTION": "collections", "LIGHT": "lights", "CURVE": "curves"}
    with bpy.data.libraries.load(str(path), link=True, relative=True) as (_, linked):
        for kind, items in by_type.items():
            setattr(linked, keys[kind], list(items))
    for kind, items in by_type.items():
        for replacement in getattr(linked, keys[kind]):
            items[replacement.name].user_remap(replacement)


def split():
    if not bpy.app.background or Path(bpy.data.filepath).resolve() != CAMPUS_DIR / "campus.blend":
        raise RuntimeError("Run on campus.blend in background Blender.")
    scene = bpy.context.scene
    original = {obj.name: obj.matrix_world.copy() for obj in scene.objects}
    roots = scene.collection.children
    names = [name for group in SECTIONS.values() for name in group]
    if len(names) != len(set(names)) or set(roots.keys()) != set(names) | {
        "review · cameras and daylight", "Interior review cameras"
    } or scene.collection.objects:
        raise ValueError("Update SECTIONS for the current campus collection layout.")
    groups = {slug: [roots[name] for name in names] for slug, names in SECTIONS.items()}
    # Never reset saved edits when someone accidentally reruns the splitter.
    OUTPUT.mkdir(exist_ok=False)
    share_data(groups)
    for slug, collections in groups.items():
        section = bpy.data.scenes.new(slug)
        section.unit_settings.system = 'METRIC'
        root = bpy.data.collections.new("Campus · " + slug)
        section.collection.children.link(root)
        for collection in collections:
            root.children.link(collection)
            roots.unlink(collection)
        write_library(OUTPUT / (slug + ".blend"), {section})
        bpy.data.scenes.remove(section)

    scene["campus_sections"] = list(SECTIONS)
    scene.camera = scene.objects["02 · Gate to tower"]
    bpy.data.orphans_purge(do_recursive=True)
    for slug in groups:
        with bpy.data.libraries.load(str(OUTPUT / (slug + ".blend")), link=True,
                                     relative=True) as (_, linked):
            linked.collections = ["Campus · " + slug]
        roots.link(linked.collections[0])
    bpy.context.view_layer.update()
    if len(scene.objects) != len(original) or any(
        o.name not in original or o.matrix_world != original[o.name] for o in scene.objects
    ):
        raise ValueError("Object count, names or world transforms changed while splitting.")
    print(f"Verified {len(original)} placements across {len(groups)} sections.")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT / "assembly.blend"), compress=True)
    for slug, (target, distance) in VIEWS.items():
        frame_section(OUTPUT / (slug + ".blend"), target, distance)
    bpy.ops.wm.open_mainfile(filepath=str(OUTPUT / "assembly.blend"))
    assembled = bpy.context.scene
    if len(assembled.objects) != len(original) or any(
        obj.matrix_world != original[obj.name] for obj in assembled.objects
    ):
        raise ValueError("Saved assembly does not match the original placements.")


if __name__ == "__main__":
    split()
