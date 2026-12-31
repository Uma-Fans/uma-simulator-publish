"""Translate the campus node families into linear RGBA texels for campus.gdshader.

One row per Blender material. Fixed columns hold BSDF and pattern parameters.
The remaining columns sample the actual Color Ramp, including narrow marble veins.
"""

from collections import defaultdict

import numpy as np
from summer_materials import profiles

PLAIN, GRAIN, BRICK, VENEER, TWILL = range(5)
RAMP_START = 16
RAMP_SIZE = 256


def value(node, key):
    return node.inputs[key].default_value


def write_finish(row, material):
    nodes = defaultdict(list)
    for node in material.node_tree.nodes:
        nodes[node.type].append(node)
    (surface,) = nodes["BSDF_PRINCIPLED"]
    alpha = value(surface, "Alpha")
    backlight = 0.0
    for mix in nodes["MIX_SHADER"]:
        if mix.inputs[0].is_linked:
            continue  # Cycles shadow-ray override
        if nodes["BSDF_TRANSPARENT"]:
            alpha *= 1 - value(mix, 0)
        if nodes["BSDF_TRANSLUCENT"]:
            backlight = value(mix, 0)
    row[0] = (*value(surface, "Base Color")[:3], value(surface, "Roughness"))
    row[1] = [
        value(surface, k)
        for k in ("Metallic", "Specular IOR Level", "Coat Weight", "Coat Roughness")
    ]
    emission = np.array(value(surface, "Emission Color")[:3]) * value(
        surface, "Emission Strength"
    )
    row[2] = (*emission, backlight)
    row[3] = (
        alpha,
        value(surface, "Transmission Weight"),
        value(surface, "IOR"),
        value(surface, "Sheen Weight"),
    )

    # Pattern mode, signed relief in metres, world/object coordinates and water motion.
    if nodes["BUMP"]:
        bump = nodes["BUMP"][0]
        row[4, 1] = (
            value(bump, "Distance")
            * value(bump, "Strength")
            * (-1 if bump.invert else 1)
        )
    # Z-up local coordinate direction and the finish profile match finishes.py.
    # Normal-only geometry nodes do not switch the base grain into world space.
    row[4, 2] = any(n.outputs["Position"].is_linked for n in nodes["NEW_GEOMETRY"])
    if "surface_family" in material:
        axis = np.eye(3)[material["fibre_axis"]]
        row[13] = (material["surface_family"], *axis)
        row[14] = list(material["surface_profile"])
    if "water_profile" in material:
        row[4, 3] = material["water_profile"]
        row[15, 0] = {1: 0.016, 2: 0.008, 3: 0.0029, 4: 0.020, 5: 0.023}[
            material["water_profile"]
        ] * 0.59
    elif row[3, 1] or material.name == "Lily pond • deep green":
        row[4, 3] = 2 if "Curtain" in material.name else 1
    row[5, :3] = 1
    for vector in nodes["VECT_MATH"]:
        if vector.operation in ("MULTIPLY", "DOT_PRODUCT"):
            row[5, :3] = value(vector, 1)
    noises = nodes["TEX_NOISE"]
    if noises:
        row[4, 0] = GRAIN
        row[6] = [
            value(noises[0], k) for k in ("Scale", "Detail", "Roughness", "Distortion")
        ]
        if len(noises) == 2:
            row[5, 3] = value(noises[1], "Scale")
            if nodes["MIX_RGB"]:
                row[10, 0] = value(nodes["MIX_RGB"][0], 0)

    if nodes["TEX_BRICK"]:
        (brick,) = nodes["TEX_BRICK"]
        row[4, 0] = BRICK
        row[0, :3] = value(brick, "Color1")[:3]
        row[7] = (
            value(brick, "Brick Width"),
            value(brick, "Row Height"),
            value(brick, "Mortar Size"),
            brick.offset,
        )
        row[8] = (*value(brick, "Color2")[:3], value(brick, "Bias"))
        row[9] = (*value(brick, "Mortar")[:3], value(brick, "Mortar Smooth"))
        row[10] = (
            bool(nodes["COMBXYZ"]),
            value(brick, "Scale"),
            brick.offset_frequency,
            value(nodes["MIX_RGB"][0], 0) if nodes["MIX_RGB"] else 0,
        )
    elif nodes["MAP_RANGE"]:
        row[4, 0] = VENEER
        (limits,) = nodes["MAP_RANGE"]
        row[10] = (
            value(limits, 3),
            value(limits, 4),
            *(value(m, 0) for m in nodes["MIX_RGB"]),
        )
        row[11] = [value(n, "Scale") for n in noises]
        row[12, 0] = value(nodes["VECT_MATH"][1], 1)[0]
    elif any(n.operation == "FRACT" for n in nodes["MATH"]):
        row[4, 0] = TWILL
        row[10, 0] = value(
            next(n for n in nodes["MATH"] if n.operation == "MULTIPLY"), 1
        )

    if nodes["VALTORGB"]:
        ramp = nodes["VALTORGB"][0].color_ramp
        row[RAMP_START:] = [
            ramp.evaluate(t / (RAMP_SIZE - 1)) for t in range(RAMP_SIZE)
        ]
    elif row[4, 0] == GRAIN:
        if nodes["MIX_RGB"]:
            (mix,) = nodes["MIX_RGB"]
            row[RAMP_START:] = np.linspace(value(mix, 1), value(mix, 2), RAMP_SIZE)
        else:
            row[RAMP_START:, :3] = row[0, :3]


def material_table(materials):
    table = np.zeros((len(materials), RAMP_START + RAMP_SIZE, 4), np.float32)
    for row, material in zip(table, materials):
        write_finish(row, material)
    return profiles([m.name for m in materials], table)
