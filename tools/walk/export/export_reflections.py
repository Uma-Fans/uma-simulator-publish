"""Capture linear lighting at the fountain, lily pond and indoor pool."""

import math

import bpy


def export_reflections(directory):
    # Use a temporary scene without timeline camera cuts. Leave the original
    # markers and camera untouched, including the opening shot at frame one.
    scene = bpy.context.scene.copy()
    camera = bpy.data.cameras.new("Reflection")
    eye = bpy.data.objects.new("Reflection camera", camera)
    try:
        for marker in list(scene.timeline_markers):
            scene.timeline_markers.remove(marker)
        scene.frame_set(1)
        scene.collection.objects.link(eye)
        scene.camera = eye
        eye.rotation_euler.x = math.pi / 2
        camera.type = "PANO"
        camera.panorama_type = "EQUIRECTANGULAR"
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 8
        scene.cycles.max_bounces = 3
        scene.cycles.use_denoising = True
        scene.render.resolution_x = 1024
        scene.render.resolution_y = 512
        scene.render.resolution_percentage = 100
        scene.render.use_persistent_data = True
        scene.render.image_settings.file_format = "OPEN_EXR"
        scene.render.image_settings.color_depth = "16"
        scene.render.image_settings.color_mode = "RGB"
        for name, position in [
            ("pond", (48.33, 25.633, 0.58)),
            ("fountain", (0, 84.8, 2.75)),
            ("pool_hall", (144, 57, 2.05)),
        ]:
            eye.location = position
            scene.render.filepath = str(directory / (name + ".exr"))
            bpy.ops.render.render(scene=scene.name, write_still=True)
    finally:
        bpy.data.scenes.remove(scene)
        bpy.data.objects.remove(eye)
        bpy.data.cameras.remove(camera)
