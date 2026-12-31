"""Render a three-angle review from the saved Blender playback action."""
import argparse
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_motion import VIEWS

# Inspect both sides of transfers and each contact event before rendering.
BEATS = {
    "jump": [5, 14, 20, 29, 46, 53, 61, 76], "bound": [7, 16, 22, 31, 41, 48, 53, 69],
    "leap": [7, 16, 22, 31, 41, 48, 53, 69], "upstairs": [32, 52, 68, 86, 98, 125, 146, 164],
    "downstairs": [18, 34, 50, 66, 84, 101, 124, 151], "climb": [12, 26, 53, 80, 116, 142, 165, 188],
    "swim": [19, 58, 104, 127, 197, 343, 359, 393], "bike": [16, 29, 41, 68, 113, 148, 198, 225],
    "kick": [6, 14, 24, 30, 32, 37, 46, 55], "sit": [46, 92, 129, 157, 205, 321, 708, 785],
    "read": [41, 89, 121, 201, 356, 370, 429, 483], "eat": [74, 149, 205, 272, 296, 331, 718, 830],
    "rest": [22, 52, 74, 93, 139, 227, 265, 306], "launch": [4, 35, 43, 54, 61, 72, 88, 122],
    "finish": [0, 12, 51, 100, 153, 190, 218, 253],
    "incline": [8, 24, 40, 56, 65, 78, 92, 115], "decline": [8, 24, 40, 56, 65, 78, 92, 115],
    "trainer": [17, 32, 44, 81, 112, 147, 212, 228],
    "dash": [17, 68, 105, 143, 156, 164, 217, 249], "bank": [128, 152, 164, 178, 192, 207, 222, 252],
    "flightup": [5, 10, 12, 14, 18, 20, 23, 26], "flightdown": [1, 4, 6, 8, 10, 14, 20, 26],
    "vault": [5, 15, 24, 30, 40, 48, 54, 72],
    "ladder": [0, 18, 39, 65, 95, 122, 151, 208],
    "dive": [9, 21, 33, 48, 60, 78, 104, 137], "plunge": [10, 22, 34, 51, 62, 79, 105, 135],
    "splash": [4, 18, 33, 45, 58, 72, 89, 120], "runin": [2, 7, 11, 22, 35, 51, 66, 88],
    "idle": [9, 89, 136, 201, 268, 354, 383, 462], "door": [4, 14, 22, 31, 54, 74, 82, 95],
    "greet": [3, 14, 23, 29, 36, 43, 53, 81]
}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("out", type=Path)
    p.add_argument("--views", type=lambda s: s.split(","), default=list(VIEWS))
    p.add_argument("--clips", type=lambda s: s.split(","))
    p.add_argument("--preview", action="store_true")
    p.add_argument("--width", type=int, default=640)
    p.add_argument("--aa", choices=["OFF", "5", "8", "11", "16", "32"], default="8")
    args = p.parse_args(sys.argv[sys.argv.index("--")+1:])
    scene = bpy.context.scene
    markers = sorted((m.frame, m.name) for m in scene.timeline_markers)
    if not bpy.app.background or not markers or markers[0][1] != "jump":
        raise ValueError("Open the 60 Hz playback take in a separate background process")
    scene.render.resolution_x = scene.render.resolution_y = args.width
    scene.display.render_aa = args.aa
    scene.render.image_settings.file_format = 'PNG'
    last = scene.frame_end
    for view in args.views:
        scene.camera = scene.objects[view]
        for i, (start, name) in enumerate(markers):
            if args.clips and name not in args.clips:
                continue
            end = markers[i+1][0] - 1 if i+1 < len(markers) else last
            scene.frame_start, scene.frame_end = start, end
            folder = args.out / view / name
            folder.mkdir(parents=True, exist_ok=True)
            if args.preview:
                for tick in BEATS[name]:
                    scene.frame_set(min(start+tick, end))
                    scene.render.filepath = str(folder / f"{tick:04}.png")
                    bpy.ops.render.render(write_still=True)
            else:
                # Blender writes the absolute timeline frame into the filename.
                scene.render.filepath = str(folder / "####.png")
                bpy.ops.render.render(animation=True)


if __name__ == "__main__":
    main()
