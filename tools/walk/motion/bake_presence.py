"""Build or reopen the private 60 Hz acting studies from Godot recordings.

Run in background Blender. Bones stay in the same coordinates as the game checks. For pivots
the grid and cameras move together through the inverse heading.
"""
import argparse
import sys
from pathlib import Path

import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from activity_rig import Rig, Samples
from activity_studio import studio_set
from bake_activities import key_action, verify_keys
from bake_motion import import_rig, studio
from studio_props import AXES, T, material, place

# The first stage has the original props and terrain sections. Subsequent
# takes have different actors and a shorter timeline for direct editing.
STAGES = [
    ("01   Facial acting", "special-week", (), "greet", 29),
    ("02   Footwork", "tokai-teio", (), "pivot", 28),
    ("03   Hip ribbons", "maruzensky", ("idle", "dash", "bank", "vault", "rest"), "dash", 184),
    ("04   Mantle", "matikane-tanhauser", ("idle", "launch", "bank", "finish"), "bank", 182),
    ("05   Locks", "daiwa-scarlet", ("idle", "dive", "splash", "swim"), "dive", 84),
    ("06   Jacket", "fuji-kiseki", ("idle", "dash", "vault", "kick"), "vault", 24),
]


# --race uses the same packed armatures, actions and verification path. Shot
# numbers are zero-based Godot ticks within each take, independent of cuts.
RACE_STAGES = [
    ("01   To the tape", "special-week", ("grid", "duel", "gold"), "gold", 319),
    ("02   In contention", "grass-wonder", ("grid", "duel", "silver"), "duel", 41),
    ("03   Runout", "matikane-tanhauser", ("spent", "gold"), "spent", 333),
    ("04   Training partner", "silence-suzuka", ("pacer", "retry"), "pacer", 572),
    ("05   On target", "tokai-teio", ("goal", "resume", "cheer"), "goal", 34),
    ("06   Passing nod", "maruzensky", ("peer", "answer"), "peer", 46),
    ("07   Cooling down", "maruzensky", ("cool",), "cool", 147),
    ("08   Short jacket", "tamamo-cross", ("dash", "bank", "vault", "kick"), "dash", 182),
    ("09   Locks", "narita-brian", ("launch", "dash", "finish"), "dash", 171),
    ("10   Mantle", "matikane-tanhauser", ("dash", "vault", "bank"), "bank", 211),
    ("11   Hip ties", "maruzensky", ("dash", "vault", "bank"), "vault", 32),
    ("12   Front panel", "fuji-kiseki", ("launch", "dash", "upstairs"), "launch", 1),
    ("13   Shoulder bow", "tm-opera-o", ("dash", "bank", "leap"), "dash", 189),
    ("14   Loose curls", "matikane-tanhauser", ("greet", "door", "jump"), "door", 23),
    ("15   Wide cuffs", "twin-turbo", ("greet", "door", "jump"), "door", 23),
]


# Submarkers use relative game ticks. Action starts are one-based in Blender.
CUES = {
    "grid": {78: "Look across", 101: "Blink", 132: "Release"},
    "duel": {41: "Rival"},
    "straight": {130: "Eyes inside", 139: "First look", 198: "Pass inside",
                 674: "Eyes outside", 683: "Second look", 774: "Pass outside",
                 800: "Dip", 840: "Tape"},
    "gold": {60: "Tape", 319: "Lift", 337: "Pump", 356: "Salute"},
    "silver": {60: "Tape", 314: "Nod"},
    "spent": {60: "Tape", 329: "Exhale"},
    "pacer": {84: "Go", 452: "Slow", 567: "Encourage"},
    "retry": {130: "Abort", 273: "Return"},
    "goal": {34: "Fist"},
    "resume": {27: "Start walking"},
    "peer": {50: "Nod"},
    "cool": {119: "Inhale", 159: "Exhale"},
    "greet": {35: "Wave"},
    "jump": {15: "Load", 34: "Arms up", 45: "Elbows down"},
    "leap": {12: "Takeoff", 67: "First stride"},
    "kick": {21: "Draw back", 32: "Strike"},
    "speed105": {25: "Panel clearance"},
}


def samples(path, clips):
    take = Samples(path)
    if not take.facial or not take.meta or take.xyz is None:
        raise ValueError(f"{path} needs a detailed recording with facial channels")
    if clips:
        selected = {}
        order = []
        for name in clips:
            block = take.clips[name]
            selected[name] = dict(block, start=len(order))
            order.extend(range(block["start"], block["start"] + block["length"]))
        take.clips = selected
        take.frames = len(order)
        take.meta = [take.meta[i] for i in order]
        for key in ("turns", "shift", "slides", "gathers", "xyz"):
            setattr(take, key, getattr(take, key)[order])
    return take


def camera(scene, title, center, direction, span):
    cam = bpy.data.objects.new(title, bpy.data.cameras.new(title))
    scene.collection.objects.link(cam)
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = span
    ray = Vector(direction).normalized()
    cam.matrix_world = T(Vector(center) + ray*3) @ (-ray).to_track_quat('-Z', 'Y').to_matrix().to_4x4()
    return cam


def head_camera(scene, arm):
    # Use the bind frame at the bone tip, so the lens continues to track
    # the face when someone changes a neck key in the saved file.
    head = arm.data.bones["Head"]
    origin = arm.matrix_world @ head.head_local
    lens = camera(scene, "Portrait", origin + Vector((0, -.074, .059)), (-.18, -1, .04), .352)
    rest = arm.matrix_world @ head.matrix_local @ T((0, head.length, 0))
    local = rest.inverted() @ lens.matrix_world
    lens.parent = arm
    lens.parent_type = 'BONE'
    lens.parent_bone = "Head"
    lens.matrix_basis = local
    lens.data.clip_start = 2.75
    return lens


def footwork(scene, take):
    # A real floor with ten-centimetre squares. It is only a visual
    # reference. Toe drift is measured in world space by check_presence.
    data = bpy.data.meshes.new("10 cm tiles")
    points, faces = [], []
    for x in range(-21, 21):
        for y in range(-21, 21):
            i = len(points)
            points.extend([((x+dx)*.1, (y+dy)*.1, -.002)
                           for dx, dy in ((0, 0), (1, 0), (1, 1), (0, 1))])
            faces.append((i, i+1, i+2, i+3))
    data.from_pydata(points, [], faces)
    for tint in ("cedde2", "b8cace"):
        data.materials.append(material(tint))
    for face in data.polygons:
        face.material_index = (face.index//42 + face.index) % 2
    floor = bpy.data.objects.new(data.name, data)
    scene.collection.objects.link(floor)
    full = camera(scene, "Turn", (0, 0, .92), (1, -3.1, .62), 2.26)
    feet = camera(scene, "Plant", (0, 0, .164), (.93, -2, 1.14), .79)
    overhead = camera(scene, "Pads", (0, 0, 0), (0, 0, 1), .72)
    overhead.data.clip_start = 2.855
    roots = [AXES @ Quaternion(m["root"][3:]).inverted().to_matrix().to_4x4() @ AXES.inverted()
             for m in take.meta]
    for item in (full, feet, overhead, floor):
        fixed = item.matrix_world.copy()
        place(item, list(range(1, take.frames+1)), [q @ fixed for q in roots], show=False)
    return full


def stage(scene, take, title, label, tick):
    arm = import_rig(scene, take.slug)
    rig = Rig(take, arm)
    arm.name = take.slug + "   /   60 Hz"
    scene["actor"] = arm.name
    scene.render.fps = 60
    scene.render.fps_base = 1
    markers = {name: c["start"]+1 for name, c in take.clips.items()}
    key_action(rig, title, take.shift, take.turns, markers, take.gathers, take.slides)
    studio(scene, take.slug)
    scene.render.resolution_y = scene.render.resolution_x = 900
    scene.world.color = (.829, .871, .907)
    portrait = head_camera(scene, arm)
    if label == "greet":
        if not take.geometry:
            raise ValueError("Pass --props when recording the main take")
        studio_set(scene, take)
        scene.display.shading.show_cavity = False
        scene.camera = portrait
    elif label == "pivot":
        scene.camera = footwork(scene, take)
    else:
        scene.camera = camera(scene, "Fabric", (0, .06, .97), (-1.15, 1.7, .26), 2.39)
    scene.frame_set(markers[label]+tick)
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    return markers


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("activities", type=Path)
    p.add_argument("presence", type=Path)
    p.add_argument("--race", type=Path, help="Build the race and training scenes using these race acting takes")
    p.add_argument("--cruise", type=Path, help="Include the seven steady speeds captured by check_stride.gd --out")
    p.add_argument("--straight", type=Path, help="Add the final 308 m and opposite-side passes from --clips straight")
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--save", type=Path)
    mode.add_argument("--verify", action="store_true")
    args = p.parse_args(sys.argv[sys.argv.index("--")+1:])
    if (args.cruise or args.straight) and not args.race:
        p.error("--cruise and --straight belong to the race study")
    window = bpy.context.window
    if args.save:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        window = bpy.context.window
    guide = ["ACTING STUDIES   /   60 Hz\n",
             "Use the scene menu for each rig. Markers name the first frame of each take.",
             "The Portrait camera follows the head. Choose an armature, enable overlays and enter Pose Mode to edit.",
             "In Footwork, Turn, Plant and Pads share a 10 cm floor. The reference moves with the camera.",
             "The full activity stage includes the recorded props. Other stages isolate the character.",
             "Keep this file local with the source models. Edit the game drivers to change live behaviour.\n"]
    stages = list(RACE_STAGES if args.race else STAGES)
    if args.cruise:
        speeds = ("speed20", "speed60", "speed105", "speed150", "speed200", "speed220", "speed270")
        stages.append(("16   Steady speeds", "fenomeno", speeds, "speed105", 25))
    if args.straight:
        for label, actor, tick in (("Trailing locks", "darley-arabian", 152),
                                   ("Chest knot", "meisho-doto", 118),
                                   ("Second pass", "matikane-tanhauser", 682)):
            stages.append((f"{len(stages)+1:02}   {label}", actor, ("straight",), "straight", tick))
        guide.append("In the final straight scenes, follow the eyes and head markers on each side. "
                     "Choose the Shoulder camera to inspect the hair or bow beside the upper arm.\n")
    if args.race:
        guide[0] = "PHOTO FINISH   /   Race and training studies   /   60 Hz\n"
        guide[3:5] = [
            "Each actor is staged in local space. The game controls heading, course distance and rank.",
            "In the gold take the tape is tick 60. The short jacket study opens on dash tick 182.",
            "Use Portrait to inspect expressions, Track for the dip and Grandstand for the arm lift.",
        ]
    total, peak = 0, 0.
    for i, (title, slug, clips, label, tick) in enumerate(stages):
        directory = args.presence if label in ("pivot", "cool") else args.activities
        if args.race and label in ("gold", "duel", "spent", "pacer", "goal", "peer"):
            directory = args.race
        if label == "speed105":
            directory = args.cruise
        elif label == "straight":
            directory = args.straight
        path = directory / (slug+".json")
        take = samples(path, clips)
        total += take.frames
        if args.verify:
            scene = bpy.data.scenes[title]
            window.scene = scene
            rig = Rig(take, scene.objects[scene["actor"]])
            peak = max(peak, verify_keys(rig))
        else:
            if i:
                window.scene = bpy.data.scenes.new(title)
            scene = window.scene
            scene.name = title
            first = stage(scene, take, title, label, tick)
            if args.race:
                scene.display.shading.show_cavity = False
                front = camera(scene, "Grandstand", (0, -.04, .97), (-.21, -3, .24), 2.29)
                side = camera(scene, "Track", (0, -.12, .91), (3.5, -.15, .2), 2.53)
                if label == "straight":
                    # The bow is seen from in front, long locks from the rear.
                    toward = (-1.05, -1.7, .24) if slug == "meisho-doto" else (1.12, 1.65, .33)
                    scene.camera = camera(scene, "Shoulder", (0, -.18, 1.18), toward, 1.44)
                    scene.timeline_markers.new("Clearance", frame=first[label] + tick)
                elif label in ("dash", "bank", "vault", "launch", "speed105"):
                    scene.camera = side
                else:
                    scene.camera = front
                for clip, at in first.items():
                    for relative, cue in CUES.get(clip, {}).items():
                        scene.timeline_markers.new(cue, frame=at + relative)
                if label in ("dash", "launch", "bank", "vault"):
                    scene.timeline_markers.new("Clearance", frame=first[label] + tick)
            guide.append(f"{title}   /   {slug}\n" + "    ".join(f"{k} {v}" for k, v in first.items()) + "\n")
            bpy.data.texts.remove(bpy.data.texts["Read me"])
    if args.verify:
        print(f"Reopened {len(stages)} stages at 60 Hz, {total} keyed frames, peak {peak:.7f} mm")
        return
    window.scene = bpy.data.scenes[stages[0][0]]
    bpy.data.texts.new("Read me").write("\n".join(guide))
    for area in window.screen.areas:
        if area.type == 'VIEW_3D':
            view = area.spaces.active
            view.region_3d.view_perspective = 'CAMERA'
            view.overlay.show_overlays = False
            view.shading.color_type = 'TEXTURE'
            view.shading.show_specular_highlight = False
            view.shading.studio_light = 'paint.sl'
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(args.save.resolve()), compress=True)


if __name__ == "__main__":
    if not bpy.app.background:
        raise RuntimeError("Use background Blender to build a new file")
    main()
