"""Append all numbered studio collections and check the position of their geometry."""

import sys
from pathlib import Path

import bpy
from mathutils import Vector

if not bpy.app.background:
    raise RuntimeError("Run the asset check in a new Blender background process.")

for name in sys.argv[sys.argv.index("--") + 1 :]:
    source = Path(name).resolve()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(str(source), assets_only=True, link=False) as (assets, loaded):
        loaded.collections = list(assets.collections)
    targets = loaded.collections
    assert len(targets) in (6, 20)
    scene = bpy.context.scene
    for n, group in enumerate(sorted(targets, key=lambda c: c.name)):
        assert group.asset_data and group.name.startswith(f"{n + 1:02} /"), group.name
        assert group.preview and min(group.preview.image_size) > 0, group.name
        assert group.all_objects and all(o.type == "MESH" for o in group.all_objects)
        node = bpy.data.objects.new(group.name, None)
        node.instance_type = "COLLECTION"
        node.instance_collection = group
        node.location = (0, 30 * n, 0)
        scene.collection.objects.link(node)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    low = {}
    count = 0
    for part in dg.object_instances:
        if part.is_instance and part.object.type == "MESH":
            count += 1
            group = part.parent.name
            base = min((part.matrix_world @ Vector(p)).z for p in part.object.bound_box)
            low[group] = min(low.get(group, float("inf")), base)
    assert len(low) == len(targets), (len(low), len(targets))
    assert count == sum(len(c.all_objects) for c in targets)
    # The append API retains a source record. Check the actual datablocks for links.
    assert all(
        item.library is None
        for seq in (targets, bpy.data.objects, bpy.data.meshes, bpy.data.materials)
        for item in seq
    )
    for k, z in sorted(low.items()):
        print(k, round(z, 5))
    if len(targets) == 20:
        assert all(abs(z) < 0.002 for z in low.values()), low
    print(
        f"{source.name} passed: {len(targets)} asset previews and {count} placed mesh objects", flush=True
    )
