"""Collect showcase models from across campus and frame them in the furniture studio."""

from math import pi

import bpy
from mathutils import Matrix, Vector

# Stable names of source meshes. The coach is a complete multi-part exhibit.
MODELS = [
    ("City bicycle", "City bicycle   /   step through", 0.27, 0.14),
    ("Reception lamp", "Banker’s lamp   /   jade glass", 0.48, 0.22),
    ("Rotary telephone", "Telephone   /   rotary dial", -0.4, 0.56),
    ("Visitor book", "Guest book   /   ruled leaves and fountain pen", 0.34, 0.92),
    ("Grand piano", "Grand piano   /   88 keys and score", 0.79, 0.48),
    ("Music stand", "Rehearsal   /   score on stand", 0.38, 0.18),
    ("Painting easel", "Easel and paint pans", 0.41, 0.22),
    ("Sewing machine", "Singer and folded cloth", -0.44, 0.21),
    ("Ward bed", "Ward   /   linen and enamel", 1.01, 0.42),
    ("Nursing cart", "Ward   /   cart", -0.51, 0.24),
    ("Store checkout", "Counter   /   register and change", 0.45, 0.26),
    ("Espresso machine", "Espresso machine", -0.55, 0.31),
    ("Lunch box", "Lacquered lunch box   /   tea and rice", 0.564, 0.697),
    ("Celadon tea service", "Celadon tea service", -0.571, 0.601),
    ("Watering can", "Galvanised watering can", 0.28, 0.31),
    ("Orrery", "Orrery", 0.386, 0.509),
    ("Race hurdle", "Infield • adjustable hurdle", 0.581, 0.267),
    ("Match clock", "Two-dial match clock", -0.452, 0.311),
    ("Academy model", "Campus   /   architectural maquette", -0.45, 0.548),
    ("Academy coach", None, 0.441, 0.237),
]


def subjects():
    result = []
    for title, key, side, rise in MODELS:
        if key:
            things = [bpy.data.objects[key]]
        else:
            things = [
                o
                for o in bpy.data.collections["Travel   /   Tracen Academy coach"].all_objects
                if o.type == "MESH"
            ]
        assert all(o.parent is None and o.type == "MESH" for o in things), title
        result.append((title, things, side, rise))
    return result


def display(entries, exhibit, set_lights, camera):
    for i, (title, things, side, rise) in enumerate(entries, 1):
        turn = -pi / 2 - things[0].rotation_euler.z if len(things) == 1 else pi / 2
        rz = Matrix.Rotation(turn, 3, "Z")
        points = [rz @ (o.matrix_world @ Vector(p)) for o in things for p in o.bound_box]
        limits = [(min(q), max(q)) for q in zip(*points)]
        mount = Vector(((limits[0][0] + limits[0][1]) / 2, (limits[1][0] + limits[1][1]) / 2, limits[2][0]))
        h = limits[2][1] - mount.z
        p = exhibit(f"{i:02d} / {title}", things, rz.transposed() @ mount, turn)
        for o in things:
            o["asset_source"] = "Tracen Academy   /   " + title
        eye = Vector((-1, side, rise)).normalized()
        axis = (-eye).to_track_quat("-Z", "Y").inverted()
        target = Vector((0, 0, h * 0.5))
        lens = 49
        distance = max(
            pt.z + max(abs(pt.x), 1.5 * abs(pt.y)) * lens * 2.39 / 36
            for pt in [axis @ (q - mount - target) for q in points]
        )
        scale = max(h * 0.97, (limits[1][1] - limits[1][0]) * 0.61, (limits[0][1] - limits[0][0]) * 0.6)
        # Backdrops are separated by 340 m. The coach is the final study.
        set_lights(p, 1, scale)
        camera(target + eye * distance, target, lens, title.lower().replace(" ", "-"))
