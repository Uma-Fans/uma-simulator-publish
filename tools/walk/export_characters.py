"""Build local, skinned GLBs from the character FBX and atlas directories."""

import sys
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "design" / "characters"
MODELS = ROOT / "art" / "characters"


def bind_textures(source):
    """Match each material to its own outfit variant, including shared tail atlases."""
    directory = source / "textures"
    body, = directory.glob("tex_bdy????_??_diff.png")
    character_id = body.name[7:11]
    for material in bpy.data.materials:
        part, _, alpha = material.name.split(".")[0].partition("_Alpha")
        atlas = part.removeprefix("mtl_")
        if atlas.startswith("tail"):
            filename = f"tex_{atlas}_{character_id}_diff.png"
        elif atlas.endswith("_eye"):
            filename = f"tex_{atlas}0*.png"
        else:
            if atlas.endswith("_mayu"):
                atlas = atlas.removesuffix("_mayu") + "_face"
            filename = f"tex_{atlas}_diff.png"
        matches = list(directory.glob(filename))
        if not matches:
            # Fenomeno's hair and Super Creek's tail are only in the converted set.
            fallback = source / "gltf" / "textures" / f"{part}_baseColor.png"
            if fallback.is_file():
                matches = [fallback]
        if len(matches) != 1:
            raise ValueError(f"{source.name}: expected one diffuse texture for {material.name}, found {matches}")

        nodes = material.node_tree.nodes
        shader = nodes["Principled BSDF"]
        shader.inputs["Roughness"].default_value = 0.85
        shader.inputs["Metallic"].default_value = 0.0
        shader.inputs["Specular IOR Level"].default_value = 0.0
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(str(matches[0]), check_existing=True)
        material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
        if alpha:
            material.node_tree.links.new(texture.outputs["Alpha"], shader.inputs["Alpha"])


def export_character(fbx):
    source = fbx.parent.parent
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(fbx))
    rig, = (obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE")

    # One batch is stored at 1/8 scale. Keep the height differences within each batch.
    bones = rig.data.bones
    span = (rig.matrix_world.to_3x3() @ (bones["Head"].head_local - bones["Ankle_L"].head_local)).z
    if 0.12 < span < 0.18:
        rig.scale *= 8.0
        span *= 8.0
    if not 1.0 < span < 1.5:
        raise ValueError(f"{source.name}: unexpected head-to-ankle span of {span} m")
    bind_textures(source)
    destination = MODELS / f"{source.name}.glb"
    with TemporaryDirectory(dir=MODELS) as directory:
        output = Path(directory, destination.name)
        result = bpy.ops.export_scene.gltf(
            filepath=str(output),
            export_format="GLB",
            export_animations=False,
            export_morph=False,
        )
        if "FINISHED" not in result:
            raise RuntimeError(f"Failed to export {source.name}")
        output.replace(destination)
    print(f"Exported {destination.name} ({span:.3f} m head to ankle)", flush=True)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if args[:1] == ["--root"]:
        if len(args) < 3:
            raise SystemExit("Usage: --root <umamu-characters> <slug>... | --roster")
        checkout = Path(args[1]).resolve()
        SOURCES = checkout / "design" / "characters"
        MODELS = checkout / "art" / "characters"
        args = args[2:]
    if not args:
        raise SystemExit("Usage: export_characters.py -- [--root DIR] <slug>... | --roster")
    installed = {path.parent.parent.name: path for path in SOURCES.glob("*/source/*.fbx")}
    if not installed:
        raise SystemExit(f"No local character FBXs in {SOURCES}")
    if args == ["--roster"]:
        args = sorted(installed, key=lambda slug: (slug != "special-week", slug))
    MODELS.mkdir(parents=True, exist_ok=True)
    for slug in args:
        if slug not in installed:
            raise SystemExit(f"Missing local FBX for {slug}")
        export_character(installed[slug])
