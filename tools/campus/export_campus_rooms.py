"""从 design/room-model/ 提取本地室内家具原型，并按校园现有房间锚点导出为 art/campus/local-rooms/rooms.glb。

首次运行会生成可编辑原型文件 furniture.blend；仅保留基础色顶点属性以供运行时单材质替换，严禁将本地室内包随公开构建分发。
"""
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy
from mathutils import Vector

REPO_ROOT = Path(__file__).resolve().parents[2]
CAMPUS_DIR = REPO_ROOT / "art" / "campus"
PACK = REPO_ROOT / "design" / "room-model"
OUTPUT = CAMPUS_DIR / "local-rooms"
FURNITURE = OUTPUT / "furniture.blend"
LAYOUT = {
    "desk": (-2.0, -1.0, 0), "chair": (-2.0, -0.4, 0),
    "left": (-0.6, 0, 0), "right": (0.65, 0, 0),
    "gym": (1.95, 0, 0), "cart": (-2.0, 1.0, 0),
}


def extract(room, group, name, bounds, dimensions, reverse=False):
    """Take a complete freestanding piece between gaps in the source mesh.

    Preserve the room palette as corner colors, so each shared model needs
    only one surface. The original procedural Cycles shaders stay in the pack.
    """
    source, = PACK.glob(f"*/SM_Room_{room}.blend")
    with bpy.data.libraries.load(str(source), link=False) as (_, data):
        data.objects = ["SM_Room_" + group]
    obj, = data.objects
    mesh = obj.data
    xmin, xmax, ymin, ymax = bounds
    points = [obj.matrix_world @ v.co for v in mesh.vertices]
    selected_ids = [i for i, p in enumerate(points) if xmin < p.x < xmax and ymin < p.y < ymax]
    indices = {key: i for i, key in enumerate(selected_ids)}
    vertices = [points[i] for i in indices]
    faces, colors = [], []
    palette = []
    for mat in mesh.materials:
        shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        palette.append(tuple(shader.inputs["Base Color"].default_value[:3]) + (1.0,))
    for face in mesh.polygons:
        selected = [indices[i] for i in face.vertices if i in indices]
        if selected:
            if len(selected) != len(face.vertices):
                raise ValueError(f"{name} selection cuts a face. Review the source spacing.")
            faces.append(selected)
            colors.append(palette[face.material_index])
    if not faces:
        raise ValueError(f"No faces in {name}")
    low = Vector(map(min, zip(*vertices)))
    high = Vector(map(max, zip(*vertices)))
    pivot = (low + high) / 2
    pivot.z = low.z
    scale = Vector([size / extent if size else 1 for size, extent in zip(dimensions, high - low)])
    if reverse:
        scale.x *= -1
        scale.y *= -1
    result = bpy.data.meshes.new(name)
    result.from_pydata([(v - pivot) * scale for v in vertices], [], faces)
    result.update()
    paint = result.color_attributes.new(name="Finish", type='BYTE_COLOR', domain='CORNER')
    for face, color in zip(result.polygons, colors):
        for i in face.loop_indices:
            paint.data[i].color = color
    bpy.data.objects.remove(obj, do_unlink=True)
    return result


def build_kit():
    # The desk tops meet the existing exercise books. Bed headboards face
    # the end walls. The training machines keep their original belt axes.
    kit = {
        "desk": extract("Classroom", "Desks", "Oak pupil desk",
                        (1, 2.5, 1.03, 1.54), (0.80, 0.52, 0.784), True),
        "chair": extract("Classroom", "Desks", "Bentwood school chair",
                         (1, 2.5, 0, 1.03), (0.43, 0.43, None), True),
        "left": extract("Dorm", "Beds", "Dorm bed violet",
                        (0, 2, 1, 4), (1.02, 2.073, None)),
        "right": extract("Dorm", "Beds", "Dorm bed sage",
                         (3, 5, 1, 4), (1.02, 2.073, None)),
        "gym": extract("Gym", "Equipment", "Training treadmill",
                       (1, 3, 9, 12), (0.78, 1.87, None)),
        "cart": extract("Equipment", "BallCart", "Court ball cart",
                        (0, 3, 0, 3), (None, None, None)),
    }
    material = bpy.data.materials.new("Academy furnishings")
    material.use_nodes = True
    tree = material.node_tree
    color = tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Finish"
    tree.links.new(color.outputs["Color"], tree.nodes["Principled BSDF"].inputs["Base Color"])
    for mesh in kit.values():
        mesh.materials.append(material)
    # Save one small, editable component file. Subsequent exports use these
    # meshes in local coordinates, independent of the display arrangement.
    scene = bpy.context.scene
    scene.name = "GALgame · TracenRPG-3D · personal use only"
    for key, mesh in kit.items():
        model = bpy.data.objects.new(key, mesh)
        scene.collection.objects.link(model)
        model.location = LAYOUT[key]
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            view = area.spaces.active
            view.shading.color_type = 'VERTEX'
            view.region_3d.view_location = (0, 0, 0.45)
            view.region_3d.view_distance = 5.8
            view.region_3d.view_rotation = Vector((-0.4, 1, -0.65)).to_track_quat('-Z', 'Y')
    bpy.data.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(FURNITURE), compress=True)


def load_kit():
    with bpy.data.libraries.load(str(FURNITURE), link=True, relative=True) as (_, linked):
        linked.objects = list(LAYOUT)
    if any(o is None or o.type != 'MESH' for o in linked.objects):
        raise ValueError("The furniture file must keep all six prototype object names.")
    return {o.name: o.data for o in linked.objects}


def fit(scene, kit):
    counts = Counter()
    pieces = {}
    for obj in scene.objects:
        if obj.name.startswith("School desk."):
            key = "desk"
        elif (obj.name.startswith("Chair Classroom") and obj.location.z < 1.0
              and any(c.name.endswith("academy classrooms") for c in obj.users_collection)):
            key = "chair"
        elif obj.name.startswith("Residence bed "):
            key = "left" if int(obj.name.rsplit(".", 1)[1]) % 2 else "right"
        elif obj.name.startswith("Treadmill."):
            key = "gym"
        elif obj.name in {"Sports equipment rack.001", "Sports equipment rack.004"}:
            key = "cart"
        else:
            continue
        pieces[obj] = kit[key]
        counts[key] += 1
    if counts != dict(desk=54, chair=54, left=48, right=48, gym=11, cart=2):
        raise ValueError(f"Review changed room anchors before publishing: {counts}")
    print(f"Fitted {sum(counts.values())} anchors: {counts}")
    return pieces


def furnished_preview(scene, pieces):
    # Keep the unmodified objects linked to their districts. Only the 217
    # replacement pivots are copied, with mesh data linked from furniture.blend.
    # This review file never becomes an input to the public campus export.
    roots = scene.collection.children
    for root in list(roots):
        if not any(obj in pieces for obj in root.all_objects):
            continue
        review = bpy.data.collections.new("Review · " + root.name)
        roots.link(review)
        for obj in root.all_objects:
            if obj in pieces:
                replacement = obj.copy()
                replacement.name = obj.name
                replacement.data = pieces[obj]
                review.objects.link(replacement)
                replacement.select_set(True)
            else:
                review.objects.link(obj)
        roots.unlink(root)
    bpy.context.view_layer.update()
    scene.camera = scene.objects["I01 · Classroom"]
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            space = area.spaces.active
            space.camera = scene.camera
            space.region_3d.view_perspective = 'CAMERA'
            space.shading.type = 'SOLID'
            space.shading.color_type = 'VERTEX'
            space.overlay.show_overlays = False
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT / "preview.blend"), compress=True, copy=True)


def export():
    assembly = CAMPUS_DIR / "sections" / "assembly.blend"
    opened = Path(bpy.data.filepath).resolve()
    if not bpy.app.background or opened not in (CAMPUS_DIR / "campus.blend", assembly):
        raise RuntimeError("Open the campus or its assembly in background Blender.")
    if not FURNITURE.exists():
        OUTPUT.mkdir(exist_ok=True)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        build_kit()
        bpy.ops.wm.open_mainfile(filepath=str(opened))
    bpy.ops.object.select_all(action="DESELECT")
    scene = bpy.context.scene
    pieces = fit(scene, load_kit())
    if opened == assembly:
        furnished_preview(scene, pieces)
    else:
        for obj, mesh in pieces.items():
            obj.data = mesh
            obj.select_set(True)
    if {o.name for o in bpy.context.selected_objects} != {o.name for o in pieces}:
        raise ValueError("Room export selection does not match the fitted anchors.")
    with TemporaryDirectory(dir=OUTPUT) as tmp:
        glb = Path(tmp) / "rooms.glb"
        result = bpy.ops.export_scene.gltf(
            filepath=str(glb), export_format="GLB", use_selection=True,
            export_animations=False, export_yup=True, export_apply=False,
        )
        if "FINISHED" not in result:
            raise RuntimeError("Room export failed")
        glb.replace(OUTPUT / glb.name)


if __name__ == "__main__":
    export()
