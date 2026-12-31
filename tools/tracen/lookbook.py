"""Named stills on the timeline. Day, late-afternoon and blue-hour lighting."""

import bpy
from craft import scene, srgb
from mathutils import Vector


def cue(owner, path, *samples):
    for frame, idx in (
        (1, 0),
        (51, 1),
        (71, 2),
        (84, 2),
        (90, 0),
        (199, 0),
        (201, 1),
        (224, 1),
        (231, 2),
        (254, 2),
        (265, 0),
    ):
        sample = samples[idx]
        setattr(owner, path, sample)
        owner.keyframe_insert(data_path=path, frame=frame)


def install(cams, rig, sun, ambient, reflected, grad, sky):
    # Camera cuts are discrete. The sun, sky and fixtures blend between lighting keys.
    cue(sun.data, "energy", 3.2, 2.49, 0.096)
    cue(sun.data, "color", (1, 0.932, 0.824), (1, 0.556, 0.257), (0.29, 0.49, 1))
    cue(
        sun,
        "rotation_euler",
        sun.rotation_euler.copy(),
        Vector((-0.945, 0.237, -0.319)).to_track_quat("-Z", "Y").to_euler(),
        Vector((-0.146, 0.519, -0.911)).to_track_quat("-Z", "Y").to_euler(),
    )
    cue(
        ambient.inputs[0],
        "default_value",
        (0.644, 0.829, 1, 1),
        (0.542, 0.513, 0.737, 1),
        (0.108, 0.242, 0.623, 1),
    )
    cue(ambient.inputs[1], "default_value", 0.705, 0.47, 0.119)
    cue(reflected.inputs[1], "default_value", 1.45, 1.27, 0.82)
    for r, s, d in zip(
        grad.color_ramp.elements,
        ["ffce84", "ffab70", "8f82a5", "504366"],
        ["415891", "233873", "0c1848", "040822"],
    ):
        cue(r, "color", tuple(r.color), srgb(s), srgb(d))
    cue(sky.inputs[2], "default_value", srgb("fffefa"), srgb("ffdbc2"), srgb("243762"))
    cue(scene.view_settings, "exposure", 0.42, 0.65, 0.87)
    for ob in bpy.data.objects:
        if ob.type == "LIGHT" and "night" in ob:
            watts = ob["night"]
            if ob.get("classroom_fill"):
                cue(ob.data, "energy", ob.data.energy, 5, watts)
                cue(
                    ob.data,
                    "color",
                    tuple(ob.data.color),
                    (1, 0.846, 0.7),
                    (0.16, 0.321, 1),
                )
            elif ob.get("skylight"):
                cue(ob.data, "energy", ob.data.energy, 196, watts)
                cue(
                    ob.data,
                    "color",
                    tuple(ob.data.color),
                    (1, 0.705, 0.432),
                    (0.131, 0.297, 1),
                )
            elif ob.get("bounce"):
                # Keep the afternoon sun low while the classroom is empty, and dim it for the last period.
                midday = ob.data.energy
                for f, w, rgb in [
                    (1, ob.data.energy, (1, 0.88, 0.701)),
                    (42, 820, (1, 0.855, 0.71)),
                    (55, 4025, (1, 0.594, 0.205)),
                    (60, 3510, (1, 0.567, 0.198)),
                    (62, 1144, (1, 0.635, 0.34)),
                    (65, 619, (1, 0.56, 0.153)),
                    (71, 0, (0.29, 0.41, 1)),
                    (84, 0, (0.29, 0.41, 1)),
                    (90, midday, (1, 0.88, 0.701)),
                    (199, midday, (1, 0.88, 0.701)),
                    (201, 3160, (1, 0.601, 0.218)),
                    (224, 3160, (1, 0.601, 0.218)),
                    (231, 0, (0.29, 0.41, 1)),
                    (254, 0, (0.29, 0.41, 1)),
                    (265, midday, (1, 0.88, 0.701)),
                ]:
                    ob.data.energy = w
                    ob.data.color = rgb
                    ob.data.keyframe_insert(data_path="energy", frame=f)
                    ob.data.keyframe_insert(data_path="color", frame=f)
            else:
                cue(
                    ob.data,
                    "energy",
                    ob.data.energy,
                    0.28 * watts + 0.45 * ob.data.energy,
                    watts,
                )
    for m in bpy.data.materials:
        if "night" not in m or not m.node_tree:
            continue
        for n in m.node_tree.nodes:
            key = {"BSDF_PRINCIPLED": "Emission Strength", "EMISSION": "Strength"}.get(
                n.type
            )
            if not key:
                continue
            sock = n.inputs[key]
            cue(
                sock,
                "default_value",
                sock.default_value,
                max(sock.default_value, m["night"] * 0.28),
                m["night"],
            )
    views = {}

    def add(f, key, mood):
        if key not in cams:
            return
        label = (mood + "-" if mood != "day" else "") + key
        marker = scene.timeline_markers.new(label, frame=f)
        marker.camera = cams[key]
        views[label] = f

    closeups = ("notices", "trophies", "chalk")
    for f, key in enumerate(
        (
            name
            for name in cams
            if name not in closeups
            and not cams[name].get("district_view")
            and not cams[name].get("detail_view")
            and not cams[name].get("street_view")
        ),
        1,
    ):
        add(f, key, "day")
    for f, key in enumerate(
        (
            "avenue",
            "court",
            "tower",
            "campus",
            "dormwalk",
            "roof",
            "stairs",
            "stage",
            "figures",
            "classroom",
            *closeups,
        ),
        51,
    ):
        add(f, key, "sunset")
    for f, key in enumerate(
        (
            "court",
            "gate",
            "avenue",
            "tower",
            "figures",
            "aerial",
            "dormwalk",
            "trackway",
            "campus",
            "arcade",
            "turf",
            "deck",
            "stage",
            "classroom",
        ),
        71,
    ):
        add(f, key, "night")
    new_views = [key for key, camera in cams.items() if camera.get("district_view")]
    if len(new_views) > 90:
        raise ValueError("Extend the daytime camera range")
    for i, key in enumerate(new_views, 91):
        add(i, key, "day")
    for i, key in enumerate(
        (
            "gate",
            "court",
            "stump",
            "roof",
            "dormwalk",
            "trackway",
            "gatehouse",
            "orchard",
            "pier",
            "pool",
            "campus-store",
            "infirmary",
            "pavilions",
            "garden-passage",
            "coachseats",
            "pergola",
        ),
        201,
    ):
        if "sunset-" + key not in views:
            add(i, key, "sunset")
    for i, key in enumerate(
        (
            "stump",
            "roof",
            "trainer",
            "council",
            "library",
            "gallery",
            "campus-store",
            "infirmary",
            "tea-room",
            "gatehouse",
            "orchard",
            "pier",
            "garden-passage",
            "pavilions",
            "lunch",
            "schoolbus",
            "coachseats",
            "reception",
        ),
        231,
    ):
        if "night-" + key not in views:
            add(i, key, "night")
    for i, key in enumerate(("oak", "bond", "hardware"), 181):
        add(i, key, "day")
    streets = [key for key, camera in cams.items() if camera.get("street_view")]
    if len(streets) > 16:
        raise ValueError("Extend the town camera range")
    for i, key in enumerate(streets, 184):
        add(i, key, "day")
    for i, key in enumerate(("gardenrow", "street", "northbank", "marketlane", "fanlight"), 217):
        add(i, key, "sunset")
    for i, key in enumerate(("brickgate", "linden", "shopcorner", "station", "crossing", "gardenrow"), 249):
        add(i, key, "night")
    for i, key in enumerate(("spillway", "cascade", "pond-flow", "lane-flow")):
        add(265 + 96 * i, key, "day")
    scene.frame_start = 1
    scene.frame_end = max(views.values()) + (95 if max(views.values()) >= 265 else 0)
    opening = "court" if "court" in cams else next(iter(cams))
    scene.frame_set(views[opening])
    scene.camera = cams[opening]
    intro = bpy.data.texts.new("START HERE   •   Tracen Academy")
    intro.write("TRACEN ACADEMY     /     A summer campus study\n\n")
    intro.write("Frames 1–254 index the stills. Enter a frame below, then press F12.\n")
    intro.write(
        "Frames 265–648 play the water studies at 24 fps. Press Space to play.\n"
    )
    intro.write(
        "Use Rendered shading for optical ripples, cloth, stone, timber and metal.\n"
    )
    intro.write(
        "For free inspection, leave camera view with Numpad 0. Use the Outliner to isolate a building.\n"
    )
    intro.write(
        "All geometry, materials and lighting are in this file. One Blender unit represents one meter.\n"
    )
    intro.write(
        "The aerial layout and off-camera spaces are interpretations of the supplied illustrations.\n\n"
    )
    if "desk" in cams:
        intro.write(
            "Select Classroom 1A in the Outliner to find the furniture. Seat 24 is by the window.\n"
        )
        intro.write(
            "Each seat has a separate desk and chair. Books and bags follow their desk.\n"
        )
        intro.write(
            "Frame 1 returns to the court. Use frames 43-50 for the interior studies.\n\n"
        )
    intro.write(
        "Frames 91 onward tour the grounds and secondary buildings. Town exteriors start at 184. Late light starts at 201.\n\n"
    )
    for key, f in views.items():
        intro.write(f"{f:02}      {key:24} {scene.timeline_markers[key].camera.name}\n")
    print("View index:", views, flush=True)
    return views
