"""Render the open academy's frame 1 World as a linear HDR panorama."""

import sys
from math import pi
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy


def export_sky(path):
    destination = Path(path).resolve()
    destination.parent.mkdir(parents=True, exist_ok=True)
    # Blender copies the current values of the keyed World node sockets.
    source = bpy.context.scene
    frame, subframe, active_camera = source.frame_current, source.frame_subframe, source.camera
    try:
        source.frame_set(1)
        world = source.world.copy()
        world.node_tree.animation_data_clear()
    finally:
        source.frame_set(frame, subframe=subframe)
        source.camera = active_camera
    scene = bpy.data.scenes.new("Academy sky")
    camera = bpy.data.cameras.new("Panorama")
    eye = bpy.data.objects.new("Sky camera", camera)
    try:
        # A separate scene keeps the original animated World and campus untouched.
        scene.world = world
        scene.collection.objects.link(eye)
        scene.camera = eye
        eye.rotation_euler.x = pi / 2  # Center on Blender +Y with +Z up.
        camera.type = "PANO"
        camera.panorama_type = "EQUIRECTANGULAR"
        scene.frame_set(1)
        scene.render.engine = "CYCLES"
        scene.cycles.samples = 8
        scene.cycles.use_denoising = False
        scene.cycles.max_bounces = 0
        scene.render.resolution_x = 4096
        scene.render.resolution_y = 2048
        scene.render.resolution_percentage = 100
        image = scene.render.image_settings
        image.file_format = "OPEN_EXR"
        image.color_depth = "16"
        image.color_mode = "RGB"
        image.exr_codec = "ZIP"
        with TemporaryDirectory(dir=destination.parent) as temp:
            output = Path(temp, destination.name)
            scene.render.filepath = str(output)
            bpy.ops.render.render(scene=scene.name, write_still=True)
            output.replace(destination)
    finally:
        bpy.data.scenes.remove(scene)
        bpy.data.objects.remove(eye)
        bpy.data.cameras.remove(camera)
        bpy.data.worlds.remove(world)
    print(f"Exported {destination}")


if __name__ == "__main__":
    export_sky(sys.argv[sys.argv.index("--") + 1])
