"""统一将本地角色 FBX 与贴图导出为 Godot 使用的显示模型（art/characters/<slug>.glb）。

用法示例：
  Blender --background --python-exit-code 1 --python tools/characters/export_character_glb.py -- special-week
  Blender --background --python-exit-code 1 --python tools/characters/export_character_glb.py -- --roster
"""

from pathlib import Path
import sys
from tempfile import TemporaryDirectory

import bpy


REPO_ROOT = Path(__file__).resolve().parents[2]
CHARACTERS_ART = REPO_ROOT / "art" / "characters"
SOURCES = REPO_ROOT / "design" / "characters"


def bind_textures(source):
    """按材质槽名匹配本地 textures/ 贴图并绑定到 Principled BSDF。"""
    directory = source / "textures"
    body, = directory.glob("tex_bdy????_??_diff.png")
    # 从身体漫反射贴图文件名 tex_bdyXXXX_YY_diff.png 提取 4 位角色编号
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
            # 少数角色缺失原图时，回退读取 gltf/textures/ 下对应材质的 baseColor 贴图
            fallback = source / "gltf" / "textures" / f"{part}_baseColor.png"
            if fallback.is_file():
                print(f"{source.name}: using {fallback.name} for {material.name}")
                matches = [fallback]
        if len(matches) != 1:
            raise ValueError(f"{source.name}: expected one diffuse texture for {material.name}, found {matches}")
        texture_path, = matches
        nodes = material.node_tree.nodes
        shader = nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = (1, 1, 1, 1)
        shader.inputs["Roughness"].default_value = 0.85
        shader.inputs["Metallic"].default_value = 0.0
        shader.inputs["Specular IOR Level"].default_value = 0.0
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(str(texture_path), check_existing=True)
        material.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
        if alpha:
            material.node_tree.links.new(texture.outputs["Alpha"], shader.inputs["Alpha"])


def export(slug, *, skip_unrigged=False):
    """导入单个角色 FBX、绑定材质后导出为不带动画的显示 GLB。"""
    source = SOURCES / slug
    fbx, = (source / "source").glob("*.fbx")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(fbx))
    if not any(obj.type == "ARMATURE" for obj in bpy.context.scene.objects):
        if skip_unrigged:
            print(f"Skipping {slug}: the FBX has no armature.")
            return
        raise ValueError(f"{slug}: the FBX has no armature.")
    bind_textures(source)
    CHARACTERS_ART.mkdir(parents=True, exist_ok=True)
    destination = CHARACTERS_ART / f"{slug}.glb"
    with TemporaryDirectory(dir=destination.parent) as directory:
        output = Path(directory, destination.name)
        # 所有角色动画均由运行时动作库 art/characters/motions/<slug>.res 驱动，GLB 仅保留静态蒙皮骨架
        result = bpy.ops.export_scene.gltf(
            filepath=str(output),
            export_format="GLB",
            export_animations=False,
            export_morph=False,
        )
        if "FINISHED" not in result or not output.is_file():
            raise RuntimeError(f"Blender did not finish exporting {slug}.")
        output.replace(destination)


if __name__ == "__main__":
    slugs = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not slugs:
        raise SystemExit("Usage: export_character_glb.py -- <slug>... | --roster")
    installed = sorted(p.parent.parent.name for p in SOURCES.glob("*/source/*.fbx"))
    roster = slugs in (["--roster"], ["--all"])
    if roster:
        slugs = installed
    for slug in slugs:
        if slug not in installed:
            raise SystemExit(f"Missing local FBX for {slug}.")
        export(slug, skip_unrigged=roster)
