"""Private Blender playback stage. The action stays in place for XYZ comparisons.

Rigid equipment comes from Godot, including the animated frame fit, all book
leaves and meal changes. Simplified, open-sided sets keep contacts visible.
"""

import bpy
import numpy as np
from bake_motion import VIEWS
from mathutils import Quaternion, Vector
from studio_props import AXES, ENTRIES, T, curves, level_frame, place, props
from studio_terrain import ground


def camera_paths(scene, samples):
    for label in VIEWS:
        cam = scene.objects[label]
        shots = []
        scale = []
        for key, block in samples.clips.items():
            start, n = block["start"], block["length"]
            rows = samples.meta[start:start+n]
            walk = key in ("jump", "bound", "leap", "vault")
            width = {"jump": 3.23, "bound": 2.99, "leap": 2.99, "bike": 3.15, "trainer": 3.10,
                     "rest": 2.92, "swim": 2.91, "launch": 2.68, "vault": 3.03,
                     "door": 2.53, "flightup": 2.75, "flightdown": 2.75}.get(key, 2.4)
            angle = {"Side": (-4, 0, .19), "Three-quarter": (-3.4, -2.5, 1.05), "Rear": (0, 4, .72)}[label]
            if key in ENTRIES:
                width = 3.08 if key in ("dive", "plunge", "ladder") else 3.02
                angle = {"Side": (-4, 0, .24), "Three-quarter": (-3.45, -2.15, 2.22),
                         "Rear": (0, 3.85, 3.15)}[label]
            if key in ("greet", "idle") and label == "Three-quarter":
                angle = (-1.84, -3.72, .85)
            if key == "door":
                angle = {"Side": (-4, .16, .68), "Three-quarter": (3.67, 2.42, 1.64),
                         "Rear": (0, 4, 1.32)}[label]
            if key in ("bank", "dash") and label == "Three-quarter":
                angle = (-2.35, -3.42, .67)
            if key == "climb" and label == "Three-quarter":
                angle = (-3.6, 2.35, 1.05)
            if key == "read" and label == "Three-quarter":
                angle = (-4, -1.4, 1.29)
            if key == "swim":
                angle = {"Side": (4, 0, .21), "Three-quarter": (3.1, -2.5, 2.45),
                         "Rear": (0, 3.7, 2.4)}[label]
            if key == "rest":
                angle = (*angle[:2], .8 if label == "Side" else 2.18)
            facing = (-Vector(angle)).to_track_quat('-Z', 'Y').to_matrix().to_4x4()
            for i, row in enumerate(rows):
                h = .89
                y = 0.
                if walk:
                    h = 1.26 - .81*max(0., row["root"][1]-rows[0]["root"][1])
                if key in ENTRIES:
                    # Smooth tracking through the hip's arc. The camera stays
                    # level as the swimmer pitches into the water.
                    hip = samples.xyz[start+i, samples.bones.index("Hip")]
                    h = .83 * hip[2] + .17 * .92
                    y = hip[1] - .065
                if key == "door":
                    y, h = -.19, 1.
                if key in ("dash", "bank"):
                    y = -.105
                if key in ("bike", "trainer"):
                    h = .99
                if key == "swim":
                    h = .9 + .17*row["mix"]
                if key in ("eat", "sit", "rest"):
                    h = .895 - .137*row["mix"]
                if key in ("kick", "read"):
                    y = -.123
                camera = level_frame(row)
                if key == "ladder" and i < row['approach']:
                    # Track the sidestep facing the pool, without orbiting
                    # the character as they turn around the ladder posts.
                    base = Quaternion(rows[row['approach']]["root"][3:])
                    local = Quaternion(row["root"][3:]).inverted() @ base
                    camera = AXES @ local.to_matrix().to_4x4() @ AXES.inverted()
                shots.append(camera @ T(Vector((0, y, h)) + Vector(angle)*2.7) @ facing)
                scale.append(width)
        frames = list(range(1, samples.frames+1))
        place(cam, frames, shots, show=False)
        curves(cam.data, frames, {"ortho_scale": scale})


def detail_camera(scene, samples):
    """Follow the contact or expression with a damped fourth camera."""
    cam = bpy.data.objects.new("Detail", bpy.data.cameras.new("Detail"))
    scene.collection.objects.link(cam)
    cam.data.type = 'ORTHO'
    scale, frames, shots = [], list(range(1, samples.frames + 1)), []
    for key, block in samples.clips.items():
        start, n = block["start"], block["length"]
        rows = samples.meta[start:start+n]

        def at(bone, positions=samples.xyz[start:start+n]):
            return positions[:, samples.bones.index(bone)]

        def pair(bone):
            return .5*(at(bone + "_L") + at(bone + "_R"))

        head, hip, hands = at("Head"), at("Hip"), pair("Wrist")
        target = .76*head + .24*hip
        angle, width = (-1.75, -4, .35), 1.26
        if key in ("jump", "bound", "leap", "vault", "dash", "bank", "launch", "finish"):
            angle = (-4., -.58, .58) if key == "launch" else (-1.63, -4, .20)
            target = .68*head + .32*hip
            width = 1.40
        elif key in ("upstairs", "downstairs", "flightup", "flightdown", "incline", "decline", "kick"):
            target = .25*pair("Ankle") + .75*pair("Knee")
            if key == "kick":
                target[:, 1] -= .18
            angle, width = (4, -1.45, 1.1), 1.54 if key == "kick" else 1.46
        elif key in ENTRIES or key == "swim":
            target = .72*head + .13*hip + .15*hands
            angle, width = (-2.07, -4., 1.95), 1.37
            if key == "swim":
                angle = (2.55, -4., 1.75)
        elif key == "idle":
            target = head + (0, 0, .026)
            angle, width = (.12, -4, -.30), .76
        elif key == "greet":
            angle, width = (-.73, -4, .03), 1.09
        elif key == "door":
            angle, width = (3.8, .88, 1.02), 1.13
            target = .56*head + .44*hands
            target[:, 1] -= .13
        elif key == "climb":
            target = .73*head + .27*hands
            angle, width = (-4.0, 1.18, 1.34), 1.46
        elif key in ("bike", "trainer"):
            target = .64*head + .36*hands
            angle, width = (-2.21, -4., .97), 1.31
        elif key == "sit":
            target = .50*head + .50*hip
            angle, width = (1.48, -4., 1.72), 1.30
        elif key == "read":
            target = .59*head + .41*hands
            angle, width = (-3.9, -.62, 2.23), 1.06
        elif key == "eat":
            target = .71*head + .29*at("Wrist_R")
            angle, width = (-1.65, -4., .79), .90
        elif key == "rest":
            target = .64*head + .36*hip
            angle, width = (3.08, -2.64, 3.31), 1.37
        # The focus follows the action over about a tenth of a second.
        # Never average the end of one shot into the start of the next.
        radius = 8
        weights = np.exp(-.5*(np.arange(-radius, radius+1)/3.8)**2)
        pad = np.pad(target, ((radius, radius), (0, 0)), mode="edge")
        averaged = np.stack([np.convolve(c, weights / weights.sum(), 'valid') for c in pad.T], axis=1)
        ray = Vector(angle)
        lens = T(ray*2.7) @ (-ray).to_track_quat('-Z', 'Y').to_matrix().to_4x4()
        for i, row in enumerate(rows):
            shots.append(T(averaged[i]) @ level_frame(row) @ lens)
            scale.append(width)
    place(cam, frames, shots, show=False)
    curves(cam.data, frames, {"ortho_scale": scale})


def studio_set(scene, samples):
    scene.collection.children.link(bpy.data.collections.new("Playback set"))
    scene.render.resolution_x = scene.render.resolution_y = 640
    scene.display.render_aa = '11'
    shade = scene.display.shading
    shade.show_cavity = True
    shade.cavity_type = 'WORLD'
    shade.cavity_ridge_factor = .05
    shade.cavity_valley_factor = .65
    scene.display.matcap_ssao_distance = .17
    scene.world.color = (.842, .887, .917)
    scene.camera = scene.objects["Three-quarter"]
    camera_paths(scene, samples)
    detail_camera(scene, samples)
    props(samples)
    for name, clip in samples.clips.items():
        start = clip["start"]
        frames = list(range(start+1, start+1+clip["length"]))
        rows = samples.meta[start:start+clip["length"]]
        roots = []
        for row in rows:
            v = row["root"]
            basis = Quaternion(v[3:]).to_matrix().to_4x4()
            roots.append((AXES @ T(v[:3]) @ basis @ AXES.inverted()).inverted())
        ground(name, frames, rows, roots)
    scene.frame_set(1)
    bpy.data.texts["Read me"].write(
        "\nDisable the Playback set collection while editing action 01.\n"
        "Four cameras follow action 02, including the close-up Detail. Switch cameras with the scene properties.\n"
        "The doors, cycle, football, chair, tray, hand props, shelf books and bed are from the game.\n"
        "The other surfaces are open studio sections for inspecting motion.\n")
