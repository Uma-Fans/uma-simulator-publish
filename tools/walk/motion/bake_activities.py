"""Blender 5.x. Author rotation layers on a real rig and verify the gameplay take.

Game exports include the solved contacts, so do not use a fitted take as a new reference.
"""
import argparse
import json
import sys
from math import atan2, radians
from pathlib import Path

import bpy
import numpy as np
from mathutils import Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from activity_rig import Rig, Samples
from activity_sculpts import LOOPS, STAGES, breakdown
from activity_studio import studio_set
from bake_motion import resource_header, studio

AUTHOR = "01 | Activity controls"
PLAY = "02 | 60 Hz gameplay"
SOURCE = "Control reference.json"
OUTPUT = Path(__file__).resolve().parents[3] / "game/main/animation/baked/activity_edits.tres"
LAST = 24


def activate(arm, action):
    arm.animation_data_create()
    arm.animation_data.action = action
    arm.animation_data.action_slot = action.slots[0]
    scene = bpy.context.scene
    scene.timeline_markers.clear()
    for marker in action.pose_markers:
        scene.timeline_markers.new(marker.name, frame=marker.frame)
    scene.frame_start = 1
    scene.frame_end = int(action.frame_range[1])
    scene.frame_set(1)


def key_action(rig, title, shifts, rotations, markers, gathers, slides):
    """One key on every driven bone at every frame. Unwrap quaternion signs."""
    arm = rig.arm
    if title in bpy.data.actions:
        raise RuntimeError(f"{title} already exists. Work from the source .blend.")
    action = bpy.data.actions.new(title)
    action.use_fake_user = True
    slot = action.slots.new(id_type='OBJECT', name=arm.name)
    bag = action.layers.new("Articulation").strips.new(type='KEYFRAME').channelbags.new(slot=slot)
    for name, first in markers.items():
        action.pose_markers.new(name).frame = first
    count = len(shifts)
    values = np.empty((count, 2), dtype=np.float32)
    values[:, 0] = np.arange(1, count + 1)
    linear = bpy.types.Keyframe.bl_rna.properties["interpolation"].enum_items["LINEAR"].value
    modes = np.full(count, linear, dtype=np.int32)

    def key(bone, channel, cols):
        for i, col in enumerate(cols.T):
            values[:, 1] = col
            fc = bag.fcurves.new(bone.path_from_id(channel), index=i, group_name=bone.name)
            fc.keyframe_points.add(count)
            fc.keyframe_points.foreach_set("co", values.ravel())
            fc.keyframe_points.foreach_set("interpolation", modes)
            fc.update()

    key(rig.hip, "location", shifts @ np.array(rig.inverse).T)
    for i, (bone, rest) in enumerate(zip(rig.bones, rig.axes)):
        inv = rest.inverted()
        local = np.array([inv @ Quaternion(q) @ rest for q in rotations[:, i]])
        flipped = np.sum(local[:-1]*local[1:], axis=-1) < 0
        local[1:] *= np.cumprod(np.where(flipped, -1, 1))[:, None]
        key(bone, "rotation_quaternion", local)
        if i in rig.slides:
            key(bone, "location", slides[:, i] @ np.array(rig.slides[i]).T)
        if "MSkirt" in bone.name or i in rig.panels:
            key(bone, "scale", np.repeat(gathers[:, i, None], 3, axis=1))
    activate(arm, action)
    print(f"Keyed {title}, {count} frames on {len(rig.bones)} controls, {len(bag.fcurves)} curves")


def model_turn(degrees):
    v = Vector((radians(degrees[0]), -radians(degrees[2]), radians(degrees[1])))
    return Quaternion(v.normalized(), v.length) if v.length > 1e-9 else Quaternion()


def reference_cycle(samples, clip, stage):
    """Find one continuous pass. Reversing transfers replay the same controls."""
    info = samples.clips[clip]
    runs = [[]]
    direction = 0
    for i in range(info["start"], info["start"] + info["length"]):
        item = samples.meta[i]["keys"].get(stage)
        if item is None:
            continue
        t, strength, mirror = item
        if runs[-1]:
            prev, tick, _, handed = runs[-1][-1]
            delta = t - prev
            # Allow reverse transfers (closing a cover, rising from bed),
            # split on a turnaround, a new gesture or a loop wrap.
            if i != tick+1 or mirror != handed or abs(delta) > .5 or direction*delta < -.001:
                runs.append([])
                direction = 0
            elif abs(delta) > .001:
                direction = 1 if delta > 0 else -1
        runs[-1].append((t, i, strength, mirror))
    if not runs[0]:
        raise ValueError(f"No {stage} events in {clip}")

    def score(rows):
        return (abs(rows[-1][0] - rows[0][0]) + .28*np.mean([r[2] for r in rows])
                - .02*rows[0][3])

    best = max(runs, key=score)
    # Use exact unedited joint transforms at the nearest physical event.
    return [min(best, key=lambda row: abs(row[0] - j/LAST))[1] for j in range(LAST+1)]


def author(samples):
    if samples.fitted or samples.xyz is None:
        raise ValueError("Create an uncorrected --base recording first")
    rig = Rig(samples)
    scene = bpy.context.scene
    scene["activity_armature"] = rig.arm.name
    scene["activity_slug"] = samples.slug
    scene.render.fps = samples.fps
    scene.render.fps_base = 1.0
    reference, offsets, motions, gathers, slides, markers = {}, [], [], [], [], {}
    for clip, stages in STAGES.items():
        for stage in stages:
            ticks = reference_cycle(samples, clip, stage)
            if stage in LOOPS:
                ticks[-1] = ticks[0]
            first = len(offsets) + 1
            markers[stage] = first
            controls = list(breakdown(stage, 0.0))
            indices = [samples.bones.index(bone) for bone in controls]
            reference[stage] = {"first": first, "controls": controls,
                                "basis": samples.turns[ticks][:, indices].tolist()}
            for i, frame in enumerate(ticks):
                turns = samples.turns[frame].copy()
                for name, angles in breakdown(stage, i/LAST).items():
                    j = samples.bones.index(name)
                    turns[j] = Quaternion(turns[j]) @ model_turn(angles)
                offsets.append(samples.shift[frame])
                motions.append(turns)
                gathers.append(samples.gathers[frame])
                slides.append(samples.slides[frame])
    bpy.data.texts.new(SOURCE).write(json.dumps(reference, separators=(",", ":")))
    key_action(rig, AUTHOR, np.array(offsets), np.array(motions), markers, np.array(gathers), np.array(slides))
    studio(scene, samples.slug)
    for cam in scene.objects:
        if cam.type == 'CAMERA':
            cam.data.ortho_scale = 2.44
    info = bpy.data.texts["Read me"]
    info.clear()
    info.write(
        f"Movement study   /   {samples.slug}   /   60 Hz\n"
        "Use the Action Editor to switch actions. Enable local markers to see each block.\n"
        f"01 | Activity controls contains {LAST+1} editable poses per block (1–{len(offsets)}).\n"
        "Edit the following local rotations in Pose Mode. Keep loop endpoints equal.\n"
        "Other keys are context. The game solves contacts, root travel and secondary response.\n"
        "Re-export controls with tools/walk/motion/bake_activities.py -- --edited.\n"
        "02 | 60 Hz gameplay is the in-place, fully solved verification take.\n"
        "Keep this file with the private local character library.\n\n")
    for name, block in reference.items():
        info.write(f"{block['first']:4}   {name}    {', '.join(block['controls'])}\n")
    bpy.ops.object.select_all(action='DESELECT')
    rig.arm.select_set(True)
    bpy.context.view_layer.objects.active = rig.arm
    rig.arm.show_in_front = True
    rig.arm.data.display_type = 'STICK'
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            view = area.spaces.active
            view.overlay.show_overlays = False
            view.shading.color_type = 'TEXTURE'
            view.shading.studio_light = 'paint.sl'
            view.shading.show_specular_highlight = False
            view.region_3d.view_perspective = 'CAMERA'
    bpy.ops.file.pack_all()


def delta_vector(q):
    if q.w < 0:
        q.negate()
    v = Vector((q.x, q.z, -q.y))
    if v.length > 1e-8:
        v *= 2*atan2(v.length, q.w)/v.length
    return np.round(np.array(v), 5) + 0.0


def export_controls(path):
    scene = bpy.context.scene
    arm = scene.objects[scene["activity_armature"]]
    activate(arm, bpy.data.actions[AUTHOR])
    data = json.loads(bpy.data.texts[SOURCE].as_string())
    lines = resource_header("activity_edits") + ["LOOPS = " + json.dumps(LOOPS), "CLIPS = {"]
    total = 0
    for stage, block in data.items():
        rows = block["basis"]
        tracks = {bone: [] for bone in block["controls"]}
        for i, base in enumerate(rows):
            scene.frame_set(i + block["first"])
            for name, raw in zip(block["controls"], base):
                pb = arm.pose.bones[name]
                rest = (arm.matrix_world @ pb.bone.matrix_local).to_quaternion()
                delta = Quaternion(raw).inverted() @ rest @ pb.rotation_quaternion @ rest.inverted()
                v = delta_vector(delta)
                if not np.isfinite(v).all() or np.linalg.norm(v) > .65:
                    raise ValueError(f"Check large offset in {stage} {name}, frame {scene.frame_current}")
                tracks[name].append(v)
        lines.append(f'\t&"{stage}": {{')
        for bone, values in tracks.items():
            if stage in LOOPS:
                if np.linalg.norm(values[0] - values[-1]) > .0001:
                    raise ValueError(f"Close the {stage} loop on {bone}")
                values[-1] = values[0]
            if not np.any(values):
                continue
            total += 1
            keys = ["Vector3(" + ", ".join(f"{v:g}" for v in vec) + ")" for vec in values]
            lines.append(f'\t\t&"{bone}": [')
            for i in range(0, len(keys), 3):
                lines.append("\t\t\t" + ", ".join(keys[i:i+3]) + ",")
            lines.append("\t\t],")
        lines.append("\t},")
    path.write_text("\n".join(lines + ["}", ""]))
    print(f"Read back {total} rotation tracks from {len(data)} articulated stages into {path}")
    scene.frame_set(1)


def playback(samples, verify, stage=False, rig=None):
    scene = bpy.context.scene
    if not samples.fitted or samples.xyz is None:
        raise ValueError("Record the corrected poses with --verify")
    if rig is None:
        if samples.slug != scene["activity_slug"]:
            raise ValueError("Playback must use the matching rig")
        rig = Rig(samples, scene.objects[scene["activity_armature"]])
    markers = {name: c["start"]+1 for name, c in samples.clips.items()}
    if not verify:
        key_action(rig, PLAY, samples.shift, samples.turns, markers, samples.gathers, samples.slides)
    else:
        activate(rig.arm, bpy.data.actions[PLAY])
    if stage:
        studio_set(scene, samples)
    peak = verify_keys(rig)
    scene.frame_set(markers["leap"]+32 if "leap" in markers else 1)
    return peak


def verify_keys(rig):
    """Evaluate the actual armature, including leaf rotations and local gathers."""
    scene = bpy.context.scene
    samples = rig.samples
    peak = 0.
    angular = 0.
    stretch = 0.
    # Panels and gathered attachments have keyed scales. Leave the tiny
    # non-unit bind scales of other bones (e.g. the tail tip) alone.
    scaled = [i for i, b in enumerate(rig.bones) if "MSkirt" in b.name or i in rig.panels]
    for name, clip in samples.clips.items():
        worst = (0., "", 0)
        for frame in range(clip["start"], clip["start"] + clip["length"]):
            scene.frame_set(frame+1)
            errors = rig.error(frame)
            # Tip rotations and terminal hem scale may not affect any
            # other joint origin. Verify these channels directly, too.
            actual = np.array([q @ b.rotation_quaternion @ q.inverted()
                               for b, q in zip(rig.bones, rig.axes)])
            expected = samples.turns[frame].astype(float)
            actual /= np.linalg.norm(actual, axis=1, keepdims=True)
            expected /= np.linalg.norm(expected, axis=1, keepdims=True)
            chord = np.minimum(np.linalg.norm(actual-expected, axis=1),
                               np.linalg.norm(actual+expected, axis=1))
            angular = max(angular, np.degrees(4*np.arcsin(chord.max()/2)))
            if scaled:
                scale = np.array([rig.bones[i].scale for i in scaled])
                stretch = max(stretch, np.abs(scale - samples.gathers[frame, scaled, None]).max())
            j = errors.argmax()
            worst = max(worst, (float(errors[j])*1000, samples.bones[j], frame+1))
        print(f"{name} {clip['length']} frames, worst error {worst[0]:.7f} mm on {worst[1]} at {worst[2]}", flush=True)
        peak = max(peak, worst[0])
    print(f"Rotation peak {angular:.7f} degrees, gather scale error {stretch:.8f}")
    if not (peak < .01 and angular < .001 and stretch < 1e-5):
        raise ValueError("Godot to Blender mismatch in origin, rotation or scale")
    print(f"Verified {samples.frames} frames, {len(samples.bones)*samples.frames} bone origins, peak {peak:.7f} mm")
    return peak


def roster(folder, portraits):
    # Key and evaluate every fitted armature, even on costumes without a
    # separate skirt surface. Keep the private models out of the repository.
    shots = {"jump": (30, "Three-quarter"), "bound": (30, "Side"), "leap": (32, "Side"),
             "upstairs": (125, "Side"), "downstairs": (82, "Side"), "climb": (79, "Three-quarter"),
             "swim": (129, "Three-quarter"), "bike": (145, "Three-quarter"), "kick": (34, "Side"),
             "sit": (215, "Three-quarter"), "read": (357, "Three-quarter"), "eat": (303, "Three-quarter"),
             "rest": (180, "Three-quarter"), "launch": (22, "Side"), "finish": (122, "Side"),
             "incline": (56, "Side"), "decline": (56, "Side"), "trainer": (112, "Three-quarter"),
             "ladder": (42, "Rear"), "dive": (48, "Side"), "plunge": (58, "Three-quarter"), "splash": (53, "Side"),
             "dash": (164, "Side"), "bank": (191, "Three-quarter"), "vault": (29, "Side"),
             "runin": (32, "Side"), "flightup": (21, "Side"), "flightdown": (14, "Side"),
             "door": (21, "Three-quarter"), "greet": (28, "Three-quarter"), "idle": (125, "Three-quarter")}
    frames, controls = 0, 0
    worst = []
    for path in sorted(folder.glob("*.json")):
        s = Samples(path)
        rig = Rig(s)
        scene = bpy.context.scene
        scene.render.fps = s.fps
        scene.render.fps_base = 1.0
        if portraits:
            if not s.geometry:
                raise ValueError("Use --props for the review set")
            studio(scene, s.slug)
        peak = playback(s, False, bool(portraits), rig)
        frames += s.frames
        controls += len(s.bones)*s.frames
        worst.append((peak, s.slug))
        print(f"Roster {s.slug} {s.frames} frames, {len(s.bones)} channels, {peak:.7f} mm", flush=True)
        if portraits:
            dest = portraits / s.slug
            dest.mkdir(parents=True, exist_ok=True)
            scene.render.resolution_x = scene.render.resolution_y = 432
            for name, clip in s.clips.items():
                tick, view = shots[name]
                scene.camera = scene.objects[view]
                scene.frame_set(clip["start"] + 1 + min(tick, clip["length"]-1))
                scene.render.filepath = str(dest.resolve() / (name + ".png"))
                bpy.ops.render.render(write_still=True)
    if not worst:
        raise ValueError("No activity recordings")
    print(f"All {len(worst)} rigs, {frames} ticks, {controls} origins, worst {max(worst)}")


def main():
    if not bpy.app.background:
        raise RuntimeError("Use a separate Blender background instance")
    p = argparse.ArgumentParser(description=__doc__)
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--source", type=Path)
    mode.add_argument("--edited", action="store_true")
    mode.add_argument("--playback", type=Path)
    mode.add_argument("--verify", type=Path)
    mode.add_argument("--roster", type=Path, help="Key and verify each armature from a recording folder")
    p.add_argument("--portraits", type=Path, help="With --roster, render a highlight from each clip here")
    p.add_argument("--save", type=Path)
    p.add_argument("--studio", action="store_true", help="Add the playback set from a --props recording")
    p.add_argument("--export", type=Path, default=OUTPUT)
    args = p.parse_args(sys.argv[sys.argv.index("--")+1:])
    if args.roster:
        if args.save:
            p.error("Use --save only with one rig")
        roster(args.roster, args.portraits)
        return
    if args.source or args.edited:
        if args.source:
            author(Samples(args.source))
        export_controls(args.export)
    else:
        playback(Samples(args.playback or args.verify), args.verify is not None, args.studio and not args.verify)
    if args.save:
        bpy.ops.wm.save_as_mainfile(filepath=str(args.save.resolve()))


if __name__ == "__main__":
    main()
