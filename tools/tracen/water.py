"""Moving water in the still studies and the continuous daylight sequence.

Travel along the authored jet curves. The local time of flight t is derived
from the vertical fall, h = vz*t + g*t*t/2. Each particle is its own small
closed section, animated as a batch using linear shape keys. No Python
callbacks, drivers, cache directory or simulation bake are needed at playback.
"""

from math import pi

import bpy
import numpy as np
from finishes import Surface

FPS = 24
G = 9.81


def linear_keys(data):
    ad = data.animation_data
    for layer in ad.action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    for point in curve.keyframe_points:
                        point.interpolation = "LINEAR"
                    curve.modifiers.new("CYCLES")


class Spray:
    """Record particle paths alongside the sculpted meshes of the basin and jets."""

    def __init__(self):
        self.drops = []

    def bead(self, mesh, material, position, radii, phase, start, travel, height, n, m):
        # height is the gravitational component of the displacement over one flight.
        # Integers in frames allow emissions to repeat with no cross-scene dependencies.
        start_i = len(mesh.v)
        mesh.oval(material, position, radii, n=n, m=m)
        self.drops.append(
            (
                start_i,
                len(mesh.v),
                tuple(position),
                phase,
                tuple(start),
                tuple(travel),
                height,
            )
        )

    def animate(self, obj, jet=None):
        mesh = obj.data
        base = np.empty((len(mesh.vertices), 3), dtype=np.float32)
        mesh.vertices.foreach_get("co", base.ravel())
        x, y, z = base.T
        offsets, ids, steps = [], [], []
        for i, (lo, hi, center, phase, start, travel, height) in enumerate(self.drops):
            ids.extend([i] * (hi - lo))
            offsets.extend(range(lo, hi))
            steps.append([*center, phase, *start, *travel, height])
        parameters = np.array(steps)
        distance = parameters[:, 10]
        period = np.rint(FPS * np.sqrt(2 * distance / G))
        # Thirty-six frames contain two 18-frame falls, three 12-frame sprays
        # or six short splashes. Very small beads may repeat at different rates.
        count = 36 if jet else 12
        options = np.array([6, 9, 12, 18] if jet else [4, 6, 12])
        period = options[np.argmin(abs(period[:, None] - options), axis=1)]
        index = np.array(offsets)
        ids = np.array(ids)
        local = base[index] - parameters[ids, :3]
        if not jet:
            r = np.hypot(x, y)
            a = np.arctan2(y, x)
            flat = (r > 1.885) & (z < 0.222)
            curtain = (r > 1.915) & (r < 2.024) & (z > 0.222) & (z < 0.526)
            time = np.sqrt(np.maximum(0, 2 * (0.526 - z) / G))
        else:
            mouth, plinth, variant = jet
            dz = mouth.z + plinth - 1.211 - 0.266
            u = np.clip(
                (np.sqrt(np.maximum(0, 0.266**2 + 4 * dz * (mouth.z - z))) - 0.266)
                / (2 * dz),
                0,
                1,
            )
            cx = mouth.x * (1 - 0.86 * u)
            cy = mouth.y - (0.877 + mouth.y) * u
            column = (z > 1.216 - plinth) & (z < mouth.z)
            amplitude = np.maximum(0, np.sin(np.pi * u)) ** 0.63

        def frame(k):
            v = base.copy()
            if not jet:
                # Waves radiate from the foot of the circular weir, losing energy outward.
                phi = 2 * pi * k / count
                h = (
                    0.0059
                    * np.sin(38 * r + np.sin(14 * a) - 2 * phi)
                    * np.exp(-2 * (r - 2) ** 2)
                )
                h += 0.0021 * np.sin(
                    21 * r + 4 * np.cos(9 * a) - phi
                ) + 0.0011 * np.sin(12 * a + r * 33 - 2 * phi)
                v[flat, 2] = 0.207 + h[flat]
                dr = 0.0037 * np.cos(47 * a + time * 58 - 4 * phi) + 0.0018 * np.sin(
                    71 * a + time * 96 - 5 * phi
                )
                v[curtain, 0] += dr[curtain] * np.cos(a[curtain])
                v[curtain, 1] += dr[curtain] * np.sin(a[curtain])
            else:
                phi = 2 * pi * k / count + variant * 1.63
                f = 0.14 * np.sin(38 * u - 11 * phi) + 0.074 * np.cos(24 * u - 7 * phi)
                v[column, 0] += ((x - cx) * f + 0.005 * np.sin(16 * u - 5 * phi))[
                    column
                ] * amplitude[column]
                v[column, 1] += ((y - cy) * f + 0.004 * np.cos(21 * u - 6 * phi))[
                    column
                ] * amplitude[column]
            t = (parameters[:, 3] + k / period) % 1
            travel = parameters[:, 7:10]
            centers = parameters[:, 4:7] + t[:, None] * travel
            centers[:, 2] -= distance * t * t
            # Hide the return trip inside the liquid instead of streaking upward.
            scale = np.clip(np.minimum(t, 1 - t) * period - 0.48, 0.013, 1)
            v[index] = centers[ids] + local * scale[ids, None]
            return v

        basis = frame(0)
        mesh.vertices.foreach_set("co", basis.ravel())
        mesh.update()
        obj.shape_key_add(name="Source")
        obj["Water cycle (frames)"] = count
        for k in range(1, count):
            key = obj.shape_key_add(name=f"Flow {k:02}", from_mix=False)
            key.data.foreach_set("co", frame(k).ravel())
            for f in sorted({1, k, k + 1, k + 2, count + 1}):
                key.value = float(f == k + 1)
                key.keyframe_insert(data_path="value", frame=f)
        linear_keys(mesh.shape_keys)


def wind(m, mode):
    """Two superimposed trains of capillary waves with different drift vectors."""
    falling = mode in (2, 3)
    t = m.node_tree
    p = t.nodes.get("Principled BSDF")
    s = Surface(
        "Water • " + m.name,
        {"Seconds": "Float"},
        {"Normal": "Vector", "Roughness": "Float"},
    )
    pos = s.node("TexCoord", -1860, -40).outputs["Object"]
    time = s.src["Seconds"]
    if falling:
        waves = [
            ((0.053, 0.027, 2.35), (2.65, 2.65, 0.29), 13),
            ((-0.04, 0.017, 3.91), (3.45, 3.45, 0.35), 24),
        ]
    elif mode == 4:
        waves = [
            ((0.056, 0.102, 0.013), (1.5, 0.79, 1), 2.8),
            ((-0.121, 0.043, 0.022), (0.71, 2.23, 1), 7.4),
        ]
    else:
        waves = [
            ((0.142, -0.054, 0.018), (0.74, 1.9, 1), 3.7),
            ((-0.07, 0.125, 0.019), (1.6, 0.85, 1), 8.9),
        ]
    heights = []
    for i, (velocity, stretch, freq) in enumerate(waves):
        y = 481 - i * 553
        shift = s.vec("MULTIPLY", time, velocity, -1600, y)
        flow = s.vec("ADD", pos, shift, -1360, y)
        flow = s.vec("MULTIPLY", flow, stretch, -1120, y)
        heights.append(
            s.noise(flow, freq, -882, y, 2.6, 0.24, "Flow" if not i else "Cross wave")
        )
    texture = s.mix(0.34, *heights, -446, 208)
    b = s.node("Bump", 474, 227)
    b.inputs["Distance"].default_value = {
        1: 0.016,
        2: 0.008,
        3: 0.0029,
        4: 0.020,
        5: 0.023,
    }[mode]
    b.inputs["Strength"].default_value = 0.59
    s.link(texture, b.inputs["Height"])
    s.link(b.outputs[0], s.dest["Normal"])
    rough = s.op("MULTIPLY", heights[1], 0.094, -122, -112)
    rough = s.op("ADD", rough, 0.035 if falling else 0.009, 232, -98)
    s.link(rough, s.dest["Roughness"])
    m["water_profile"] = mode
    node = t.nodes.new("ShaderNodeGroup")
    node.node_tree = s.tree
    node.location = (p.location.x - 270, p.location.y - 610)
    node.width = 208
    seconds = node.inputs["Seconds"]
    for f in [1, 721]:
        seconds.default_value = (f - 1) / FPS
        seconds.keyframe_insert(data_path="default_value", frame=f)
    linear_keys(t)
    for k in ["Normal", "Coat Normal"]:
        t.links.new(node.outputs["Normal"], p.inputs[k])
    t.links.new(node.outputs["Roughness"], p.inputs["Roughness"])
    # Clear water is dielectric. Introduce more diffuse scatter where air enters the stream.
    tint, transmit, roughness = {
        1: ((0.66, 0.925, 0.976, 1), 0.86, 0.059),
        2: ((0.72, 0.929, 0.983, 1), 0.70, 0.095),
        3: ((0.898, 0.97, 1, 1), 0.31, 0.145),
        4: ((0.152, 0.49, 0.415, 1), 0.57, 0.065),
        5: ((0.372, 0.886, 0.973, 1), 0.855, 0.062),
    }[mode]
    for name, value in [
        ("Base Color", tint),
        ("Roughness", roughness),
        ("Transmission Weight", transmit),
        ("Metallic", 0.0),
        ("Emission Strength", 0.0),
        ("Coat Weight", 0.0),
        ("IOR", 1.333),
    ]:
        inp = p.inputs[name]
        if name == "Base Color" and inp.is_linked:
            # Keep low-contrast colour variation in highly aerated water.
            old = inp.links[0].from_node
            if old.type == "VALTORGB":
                for e, k in zip(old.color_ramp.elements, (0.841, 1.044)):
                    e.color = (*[min(1, c * k) for c in tint[:3]], 1)
            else:
                t.links.remove(inp.links[0])
        inp.default_value = value
    if mode == 5:
        # The authored surface is a single interface, there is no second pane.
        for n in t.nodes:
            if n.type == "MIX_SHADER" and not n.inputs[0].is_linked:
                n.inputs[0].default_value = 0.06
    m.diffuse_color = (*tint[:3], 0.67)


def install():
    # The pond is a shallow slab over the meadow. Give it a silt bed so
    # transmitted rays cannot see the grass beneath the surface.
    pond = bpy.data.objects.get("Sunken garden   /   reflecting pool")
    if pond:
        from craft import Mesh, mat

        mud = mat(
            "Lily pond • submerged silt",
            "17312a",
            0.87,
            grain=4.6,
            other="497469",
            bump=0.007,
        )
        bed = Mesh()
        edge = [(v.co.x, v.co.y, 0.008) for v in pond.data.vertices[:180]]
        bed.add(
            mud, edge + [(0, 0, 0.008)], [(180, i, (i + 1) % 180) for i in range(180)]
        )
        bottom = bed.finish(
            "Pond   /   silt beneath the lilies", pond.users_collection[0]
        )
        bottom.parent = pond
    for name, mode in [
        ("Font  |  Pool  /  sky", 1),
        ("Font  |  Curtain  /  aerated", 2),
        ("Font  |  Foam  /  highlights", 3),
        ("Lily pond • deep green", 4),
        ("Athletics • Swimming pool • ripple glass", 5),
    ]:
        if name in bpy.data.materials:
            wind(bpy.data.materials[name], mode)
