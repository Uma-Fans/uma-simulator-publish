"""Bake control curves and edit real, fully keyed character armatures.

Pass -- --rig poses.json --save path.blend with the output of sample_stride.gd.
Reopen the blend and use -- --edited to export the resulting bone adjustments.
Add --frames DIR for a three-camera preview.
"""
import json
import sys
from math import atan2, cos, pi, sin, tau
from pathlib import Path

import bpy
from mathutils import Quaternion, Vector

LAST = 48
OUTPUT = Path(__file__).resolve().parents[3] / "game/main/animation/baked/motion_curves.tres"
# Foot controls: forward travel and clearance (metres), pitch (radians).
# Swing begins at the back edge of support and ends at the front edge.
# Other controls store triples of independent panel values, described below.
KEYS = {
    "WALK": [(0,-.35,0,.34), (7,-.37,.027,.55), (19,-.15,.068,.29),
             (31,.17,.066,.01), (42,.37,.032,-.21), (48,.35,0,-.14)],
    # Sagittal angles in degrees: thigh drive, knee bend and boot pitch.
    # Full cycle from midstance. The toe anchor is solved per rig at runtime.
    "RUN": [(0,22,42,6), (5,0,32,25), (8,-12,31,38), (12,-6,57,52),
            (17,13,94,58), (22,41,119,49), (29,70,100,30),
            (34,65,71,14), (39,49,42,1), (44,34,38,-4), (48,22,42,6)],
    "FAST": [(0,20,38,7), (5,-11,30,34), (7,-21,26,46), (12,-17,57,56),
             (17,12,96,65), (22,47,130,62), (26,77,134,50), (30,87,110,37),
             (34,80,86,24), (39,60,57,9), (44,35,38,0), (48,20,38,7)],
    "POWER": [(0,20,38,7), (5,-14,28,35), (7,-28,25,46), (12,-23,56,62),
              (17,11,98,72), (22,47,136,68), (25,71,144,58), (30,96,116,39),
              (34,91,89,25), (39,64,56,11), (44,35,38,3), (48,20,38,7)],
    # Shoulder swing relative to chest, elbow bend, inward punch.
    "ARM": [(0,.32,1.62,.08), (6,-.34,1.74,.14), (11,-.75,1.81,.19),
            (17,-.62,1.73,.16), (24,.06,1.6,.09), (32,.83,1.39,.02),
            (36,.94,1.35,.01), (42,.75,1.43,.04), (48,.32,1.62,.08)],
    # Breathing: inhale, delayed head response and relaxed shoulder movement.
    "BREATH": [(0,0,0,0), (9,.61,.31,.46), (19,1,.94,1), (24,.92,1,.88),
               (36,.24,.46,.35), (44,.025,.06,.04), (48,0,0,0)],
    # Jump: knee tuck, trailing heel and reach, from takeoff through descent.
    "JUMP": [(0,0,0,0), (10,.65,.84,.48), (20,1,1,1), (27,.94,.87,.9),
             (39,.27,.44,.33), (48,0,0,0)],
    # Climb: palm clearance, opposite knee clearance, lateral load transfer.
    "CLIMB": [(0,0,0,0), (12,.67,.44,.8), (21,1,.91,1), (27,.87,1,.94),
              (39,.24,.36,.36), (48,0,0,0)],
    # Swim: recovery elbow bend, wrist pitch, outward clearance.
    "STROKE": [(0,.18,.03,.08), (9,.46,.16,.18), (18,1,.25,.27),
               (26,.55,.11,.08), (36,.12,-.11,0), (43,.11,-.08,.02), (48,.18,.03,.08)],
    # Pedal: spine roll, shoulder counter-rotation and neck compensation.
    "PEDAL": [(0,0,0,0), (10,.026,.039,-.019), (17,.021,.027,-.016),
              (24,0,0,0), (34,-.026,-.039,.019), (41,-.021,-.027,.016), (48,0,0,0)],
    # Kick: gaze tracking, balancing wrist, supporting shoulder.
    "KICK": [(0,0,0,0), (11,.085,.16,.07), (20,.12,.23,.1),
             (29,.018,.1,.02), (36,-.12,-.15,-.11), (48,0,0,0)],
}
LOOPS = {"RUN", "FAST", "POWER", "ARM", "BREATH", "STROKE", "PEDAL"}


def refine(curve, loop):
    """Filter each frame symmetrically. Lock takeoff and landing on open tracks."""
    samples = [curve.evaluate(i) for i in range(LAST + 1)]
    for i in range(LAST + 1):
        if not loop and i in (0, LAST):
            continue
        def value(j):
            return samples[j % LAST if loop else min(LAST, max(0, j))]
        # A centred five-sample filter preserves timing. Fade at the ends
        # to keep the authored foot speed on either side of ground contact.
        weight = 1.0 if loop else min(i, LAST - i, 4) / 4
        smooth = sum(w * value(i + d) for d, w in enumerate((1, 4, 6, 4, 1), -2)) / 16
        curve.keyframe_points.insert(i, value(i) + weight * (smooth - value(i)), options={'FAST'})
    curve.update()


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, LAST
    for name, keys in KEYS.items():
        control = bpy.data.objects.new(name, None)
        scene.collection.objects.link(control)
        control.empty_display_size = .04
        for frame, *values in keys:
            control.location = values
            control.keyframe_insert(data_path="location", frame=frame)
        action = control.animation_data.action
        bag = action.layers[0].strips[0].channelbag(action.slots[0])
        for curve in bag.fcurves:
            if name in LOOPS:
                curve.modifiers.new('CYCLES')
            elif name == "WALK" and curve.array_index == 0:
                # Match the backward velocity of a planted boot.
                slope = -.70 / LAST
                for key in (curve.keyframe_points[0], curve.keyframe_points[-1]):
                    key.handle_left_type = key.handle_right_type = 'FREE'
                    x, y = key.co
                    key.handle_left = (x - 1, y - slope)
                    key.handle_right = (x + 1, y + slope)
            curve.update()
            refine(curve, name in LOOPS)
    return scene


def resource_header(name):
    """Keep the typed resource schema and interpolation logic outside generated tables."""
    return [
        '[gd_resource type="Resource" format=3]',
        '',
        f'[ext_resource type="Script" path="res://game/main/animation/{name}.gd" id="1"]',
        '',
        '[resource]',
        'script = ExtResource("1")',
    ]


def bake(scene):
    rows = {name: [] for name in KEYS}
    for frame in range(LAST + 1):
        scene.frame_set(frame)
        graph = bpy.context.evaluated_depsgraph_get()
        for name in KEYS:
            values = list(scene.objects[name].evaluated_get(graph).location)
            if name == "WALK":
                # No negative ground clearance from overshoot between keys.
                values[1] = max(0.0, values[1])
            rows[name].append(tuple(round(x, 6) for x in values))
    lines = resource_header("motion_curves")
    for name, samples in rows.items():
        if name in LOOPS:
            assert samples[0] == samples[-1]
        lines.append(f"{name} = [")
        lines.extend(f"\tVector3{point}," for point in samples)
        lines.extend(["]", ""])
    OUTPUT.write_text("\n".join(lines))
    print(f"Baked {len(rows)} controls x {LAST + 1} frames to {OUTPUT}")


# An edit lives in the pose bone's local space in Blender. A reference
# snapshot is kept in the file so re-export never compounds offsets.
REFERENCE = "Stride reference.json"
EDITS = OUTPUT.with_name("stride_edits.tres")
PACES = ("2.0", "6.0", "10.5", "22.0")
VIEWS = {"Rear": (0, 4, 1), "Three-quarter": (-3, -3, 1.15), "Side": (-4, 0, .86)}


def studio(scene, slug):
    """Match the ground plane and camera scale across every stride block."""
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.color_type = 'TEXTURE'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.studio_light = 'paint.sl'
    scene.display.shading.show_specular_highlight = False
    scene.display.shading.background_type = 'WORLD'
    scene.world = bpy.data.worlds.new('Stride studio')
    scene.world.color = (.862, .894, .92)
    scene.view_settings.view_transform = 'Standard'
    scene.render.resolution_x, scene.render.resolution_y = 640, 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGB'
    scene.render.image_settings.compression = 12
    scene.display.render_aa = '16'
    for name, location in VIEWS.items():
        camera = bpy.data.objects.new(name, bpy.data.cameras.new(name))
        scene.collection.objects.link(camera)
        camera.data.type = 'ORTHO'
        camera.data.ortho_scale = 2.2
        camera.location = location
        camera.rotation_euler = (Vector((0, 0, .86)) - camera.location).to_track_quat('-Z', 'Y').to_euler()
        scene.camera = camera
    bpy.data.texts.new("Read me").write(
        f"Stride study | {slug}\n"
        "Switch to Pose Mode and enable overlays to see the joints.\n"
        "Frames 0–48, 49–97, 98–146 and 147–195 hold one cycle each at 2, 6, 10.5 and 22 m/s.\n"
        "Playback is in slow motion. Match the first and last key of each cycle.\n"
        "Edit the keyed rotations. Hip translation remains under game control.\n"
        "Export with tools/walk/motion/bake_motion.py -- --edited.\n"
        "Keep this file with the private character library.\n")


def render_views(scene, folder):
    folder = Path(folder).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    for name in VIEWS:
        scene.camera = scene.objects[name]
        scene.render.filepath = str(folder / (name + "-####"))
        bpy.ops.render.render(animation=True)


def polish(bone, phase, pace):
    """Frame-level adjustments on the skin: clear the waist and finish push-off."""
    side = 1 if bone.endswith("_L") else -1
    t = (phase + (0 if side == 1 else .5)) % 1
    drive = (0, .45, .8, 1)[pace]
    if bone.startswith("Arm_"):
        # When crossing the belt, separate the elbow from the skirt, then
        # bring it back towards the ribcage during the forward punch.
        load = .5 + .5 * cos(tau * (t - .72))
        return Quaternion((0, -1, 0), side * drive * (.045 + .16 * load))
    if bone.startswith("Wrist_"):
        return Quaternion((1, 0, 0), -.12 * drive * sin(tau * (t - .08)))
    if bone.startswith("Knee_") and .08 < t < .21:
        return Quaternion((1, 0, 0), -.07 * drive * sin(pi * (t - .08) / .13) ** 2)
    return Quaternion()


def import_rig(scene, slug):
    if Path(slug).name != slug:
        raise ValueError("Invalid roster slug")
    root = Path(__file__).resolve().parents[3]
    model = Path(slug + ".glb")
    for folder in (root.parent / "umamu-characters", root):
        glb = folder / "art/characters" / model
        if glb.is_file():
            with glb.open("rb") as src:
                if src.read(4) == b"glTF":
                    break
    else:
        raise FileNotFoundError(f"Install the character GLB for {slug}")
    bpy.ops.import_scene.gltf(filepath=str(glb), bone_heuristic='BLENDER')
    return next(o for o in scene.objects if o.type == 'ARMATURE')


def author(scene, source):
    text = Path(source).read_text()
    data = json.loads(text)
    if data.get("fitted"):
        raise ValueError("Export a single reference pose set before editing, to avoid applying corrections twice")
    slug = data["slug"]
    for name in KEYS:
        scene.objects[name].hide_set(True)
    arm = import_rig(scene, slug)
    scene["stride_armature"] = arm.name
    bpy.data.texts.new(REFERENCE).write(text)
    arm.animation_data_create()
    # One contiguous, fully keyed action. Each block includes its loop endpoint.
    arm.animation_data.action = bpy.data.actions.new("Stride | " + slug)
    rest_axes = {pb.name: (arm.matrix_world @ pb.bone.matrix_local).to_quaternion()
                 for pb in arm.pose.bones}
    for index, speed in enumerate(PACES):
        if len(data["clips"][speed]) != LAST + 1:
            raise ValueError(f"Expected {LAST + 1} poses for {speed} m/s")
        first = index * (LAST + 1)
        scene.timeline_markers.new(speed + " m/s", frame=first)
        previous = {}
        for i, row in enumerate(data["clips"][speed]):
            frame = first + i
            for name, raw in row["turns"].items():
                pb = arm.pose.bones[name]
                rest = rest_axes[name]
                q = rest.inverted() @ Quaternion(raw) @ polish(name, i / LAST, index) @ rest
                if name in previous and previous[name].dot(q) < 0:
                    q.negate()
                previous[name] = q
                pb.rotation_mode = 'QUATERNION'
                pb.rotation_quaternion = q
                pb.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=name)
                if name == 'Hip' or ('MSkirt' in name and name.endswith('_00')):
                    move = row["shift"] if name == 'Hip' else row.get("cloth", {}).get(name, (0, 0, 0))
                    pb.location = (arm.matrix_world @ pb.bone.matrix_local).to_3x3().inverted() @ Vector(move)
                    pb.keyframe_insert(data_path="location", frame=frame, group=name)
    scene.frame_end = len(PACES) * (LAST + 1) - 1
    scene.render.fps = 24
    studio(scene, slug)
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            view = area.spaces.active
            view.overlay.show_overlays = False
            view.shading.color_type = 'TEXTURE'
            view.shading.studio_light = 'paint.sl'
            view.shading.show_specular_highlight = False
            view.region_3d.view_perspective = 'CAMERA'
    bpy.ops.file.pack_all()


def extract_edits(scene):
    """Read the evaluated armature. Keep only nonzero model-space corrections."""
    arm = scene.objects[scene["stride_armature"]]
    reference = json.loads(bpy.data.texts[REFERENCE].as_string())
    lines = resource_header("stride_edits") + ["CLIPS = ["]
    for index, speed in enumerate(PACES):
        tracks = {}
        for i, row in enumerate(reference["clips"][speed]):
            scene.frame_set(index * (LAST + 1) + i)
            posed = arm.evaluated_get(bpy.context.evaluated_depsgraph_get())
            for name, raw in row["turns"].items():
                pb = posed.pose.bones[name]
                rest = (arm.matrix_world @ pb.bone.matrix_local).to_quaternion()
                q = Quaternion(raw).inverted() @ rest @ pb.rotation_quaternion @ rest.inverted()
                if q.w < 0:
                    q.negate()
                # Near identity, w can round to 1 while the imaginary part
                # still carries a visible correction at the end of the limb.
                v = Vector((q.x, q.z, -q.y))
                length = v.length
                if length:
                    v *= 2 * atan2(length, q.w) / length
                tracks.setdefault(name, []).append(tuple(round(c, 6) or 0.0 for c in v))
            shift = posed.pose.bones["Hip"]
            if ((arm.matrix_world @ shift.bone.matrix_local).to_3x3() @ shift.location - Vector(row["shift"])).length > .0001:
                raise ValueError("Hip translation is owned by the runtime flight and contact solver")
        lines.append("\t{")
        for bone, values in sorted(tracks.items()):
            if max(abs(c) for v in values for c in v) < 1e-5:
                continue
            if (Vector(values[0]) - Vector(values[-1])).length > .0001:
                raise ValueError(f"Open stride loop: {speed} {bone}")
            lines.append(f'\t\t&"{bone}": [')
            for start in range(0, LAST, 3):
                lines.append("\t\t\t" + " ".join(f"Vector3{v}," for v in values[start:start+3]))
            lines.append("\t\t],")
        lines.append("\t},")
    EDITS.write_text("\n".join(lines + ["]", ""]))
    print("Verified", len(PACES) * (LAST + 1), "armature frames")


if __name__ == "__main__":
    scene = bpy.context.scene if "--edited" in sys.argv else build()
    if "--rig" in sys.argv:
        author(scene, sys.argv[sys.argv.index("--rig") + 1])
    if "stride_armature" in scene:
        extract_edits(scene)
    bake(scene)
    if "--save" in sys.argv:
        scene.frame_set(159 if "stride_armature" in scene else 0)
        bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index("--save") + 1])
    if "--frames" in sys.argv:
        render_views(scene, sys.argv[sys.argv.index("--frames") + 1])
