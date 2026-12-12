# Edit the academy in sections

Open `art/campus/sections/assembly.blend` to inspect the whole campus. Open a section directly to edit it. The sections share the original gate origin, with X to the right, Y into campus and Z up, in metres. A Blender point `(x, y, z)` becomes Godot `(x, z, -y)`.

The assembly links the section collections. Saving a section and reopening the assembly picks up the change. The [exporter](../tools/campus/export_campus_glb.py) combines them at build time into the existing single `campus.glb`. This preserves the direct node paths used for spawn cameras, lights, water, grass and doors. The game still loads the whole base map at startup.

## Choose the file to edit

All section files live under `art/campus/sections/`. Keep objects inside their existing `Campus · <section>` collection or a child of it. Loose objects outside that collection will stay local to the Blender file.

| File | Contents |
| --- | --- |
| `academy.blend` | Main school, classrooms, library, reception, stairways and east return |
| `entrance.blend` | Gate, avenue, court, fountain and its animated flow |
| `sports.blend` | Sports hall, gym, courts, dining and amphitheatre |
| `residences.blend` | Eight residence blocks, bedroom furniture and courtyard circulation |
| `west.blend` | Quadrangle, alley, stump garden, pavilions and west playing field |
| `course.blend` | Training path, oval, stands and officials’ tower |
| `landscape.blend` | Site base, roads, woodland and distant hills |
| `grass.blend` | Editable planting patches and grass density |
| `interiors.blend` | Additional furnished floors across buildings, shared thresholds and room markers |
| `lighting.blend` | Interior fixture lights |
| `assembly.blend` | Linked sections, cameras, sun, spawn and lap start |
| `shared.blend` | Data library for shared meshes, materials and node groups. Inspect data in the Outliner’s Blender File view. Keep the original `../kit.blend` beside the sections folder. |

Keep names unique across sections. For a shared prop, adjust its placement in the district. Edit the linked mesh in its owning library to change every copy. Keep a single owner for each floor or wall along a seam. Avoid duplicate coplanar surfaces. When moving a doorway or stair, update [interior-access.json](../art/campus/data/interior-access.json) alongside the Blender markers. The exporter does not infer routes from geometry.

### First split on a fresh checkout

The original [campus.blend](../art/campus/campus.blend) is preserved. The [splitter](../tools/campus/split_campus_sections.py) creates local working files and refuses to replace an existing sections directory. It checks object counts and world transforms before and after reopening the assembly. The initial split has 7,923 objects and ten sections. A change to the original monolithic file after splitting does not propagate to the new files. Back up the complete sections folder with its linked libraries before rebuilding or transferring a working copy.

Run the following commands from the repository root. Skip the split when the sections already exist.

```sh
BLENDER=/Applications/Blender.app/Contents/MacOS/Blender
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
"$BLENDER" --factory-startup -b art/campus/campus.blend --python-exit-code 1 -P tools/campus/split_campus_sections.py
```

### Publish section edits to the working game

```sh
"$BLENDER" --factory-startup -b art/campus/sections/assembly.blend --python-exit-code 1 -P tools/campus/export_campus_glb.py
"$GODOT" --headless --path . --import
"$GODOT" --path . res://game/campus/campus-walk.tscn
```

Exporting the original `campus.blend` instead will rebuild the base map from that original snapshot. Both source choices write `art/campus/campus.glb` and `art/campus/data/grass-scatter.json`. Godot retains its own race surface and rail replacements.

## Local furnishings

The 19 source rooms in `design/room-model/` are credited to **GALgame 项目组 / TracenRPG-3D**. Follow the pack’s `README.md`. It limits use to personal, noncommercial study and prototyping and prohibits public redistribution. The source pack, working kit, renders and room export are local files. Both public export presets exclude the local room directory.

The [room exporter](../tools/campus/export_campus_rooms.py) uses the Blender sources to avoid the four documented Unity FBX scale and orientation issues. It extracts pieces between gaps in the meshes and rejects cuts through faces. The classroom shell measures 9.6 × 8.4 m, while the existing classrooms repeat about every 8.38 m. The replacement meshes use the current floor, aisle, book and doorway positions.

| Source rooms | Fit in this map |
| --- | --- |
| 06 classroom | 54 desks and 54 chairs across the six ground-floor classrooms |
| 07 dorm | Two bed variants, 96 placements across 48 bedrooms |
| 05 gym and 15 equipment | 11 treadmills across two floors and two ball carts beside the sports court |
| 03 cafeteria, 04 library, 17 café | Candidate table and shelf groups. Current reading lamps, counter service and walking aisles depend on different spacing. |
| 08 corridor, 09 stairs | The school already has connected passages and measured stair routes. The standalone shells have different landings and openings. |
| 01 counseling, 02 infirmary, 10 dance, 11 pool, 12 store, 13 council, 14 chairman, 16 personal, 18 photo, 19 parlor | No dedicated locations assigned. These would require choosing rooms, fitting their footprints and authoring access. |

Run the next command to create a local `art/campus/local-rooms/furniture.blend` on first use or export its saved edits on subsequent runs. The source pack is needed for the first build. For a project without sections, pass `art/campus/campus.blend` instead.

```sh
"$BLENDER" --factory-startup -b art/campus/sections/assembly.blend --python-exit-code 1 -P tools/campus/export_campus_rooms.py
"$GODOT" --headless --path . --import
```

Edit the six prototypes in **Edit Mode** in `furniture.blend`. Their object positions arrange them for inspection. Keep the object names, floor pivots, single Academy furnishings material and Finish color attribute. The exporter uses the base colors of the source shaders as vertex colors. The original procedural Cycles materials remain in the source files. To extract again from a changed source pack, first move the edited prototype file to a backup location.

When run on the assembly, the room exporter also writes `art/campus/local-rooms/preview.blend`. This generated review file opens at the classroom camera with the new furniture in place. Choose **Z → Material Preview** for the room finishes. The kit and surrounding architecture use relative links. Edit the source section for placement or `furniture.blend` for shape, then rerun the room exporter to refresh the preview. Saving changes directly to the preview will lose them on the next run.

The Blender assembly keeps the original furnishings. In Godot, [campus-preview.gd](../art/campus/campus-preview.gd) swaps meshes by object name while keeping the map transforms. Both the preview and playable scene use the same replacements. An absent kit or a missing target leaves the original furniture in place. Each replacement uses a single material surface and a box for collision. Remove the local `rooms.glb` from the project and reimport to return to the original furniture.

## Check a splice

Review cameras I01, I06, I07 and I08 in the Godot preview for the classroom, court, gym and residence. Check the terrain, fountain and doors with the [campus checks](../art/campus/README.md#room-access).

```sh
"$GODOT" --headless --path . --fixed-fps 60 --script res://game/tests/campus/check-campus-furnishings.gd
"$GODOT" --headless --path . --fixed-fps 60 --script res://game/tests/campus/check-campus-links.gd -- --geometry-only
"$GODOT" --headless --path . --fixed-fps 60 --script res://game/tests/campus/check-campus-residents.gd
```

The furniture check verifies the active palette, shared meshes and collision at each placement or checks the fallback when the kit is absent. The geometry pass walks all 103 connections both ways without residents. Omit `-- --geometry-only` to include foot traffic. Residents can occupy the exact start or destination of a route in that test.
