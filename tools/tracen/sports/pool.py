"""Swimming hall, tiled tank, lanes and diving platforms."""

from math import cos, pi, sin, sqrt

from joinery import arc_rect
from sports.architecture import arch_panel, masonry, window
from sports.site import (
    Part,
    aquatic,
    balustrade,
    brass,
    cream,
    glass,
    lead,
    light,
    luminaire,
    mat,
    oak,
    rail,
    red,
    rgb,
    rock,
    roof,
    row,
    silver,
    steel,
    steps,
    stone,
)


def tower_access(p):
    """Guard both boards and wrap the middle landing around the pillar."""
    # The original slab ends at X=-10.54 and Y=-1.585. Keep the notch
    # beside the ladder open so climbers can pass under the new landing.
    p.cube((-9.16, -1.1775, 4.751), (4.60, 0.815, 0.263), rock)
    p.cube((-11.00, -1.9425, 4.751), (0.92, 0.715, 0.263), rock)
    for i, floor in enumerate((4.8825, 8.0145)):
        balustrade(p, (-10.42, -3.72), (-6.68, -3.72), 4, floor)
        balustrade(p, (-10.42, -3.72), (-10.42, -3.12), 1, floor)
        if i:
            balustrade(p, (-10.42, -1.68), (-6.68, -1.68), 4, floor)
            balustrade(p, (-10.42, -2.28), (-10.42, -1.68), 1, floor)
        else:
            # The gap between the ladder upright and rear post is the exit.
            balustrade(p, (-11.36, -2.23), (-11.36, -0.87), 2, floor)
            balustrade(p, (-11.36, -0.87), (-6.96, -0.87), 5, floor, shared_ends=True)
            balustrade(p, (-6.96, -0.87), (-6.96, -1.68), 1, floor)


def diving_tower(p, sky):
    p.cube((-8.79, -2.7, 5.224), (0.873, 1.42, 7.13), sky)
    for i in range(2):
        z = 4.751 + 3.132 * i
        p.cube((-8.70, -2.7, z), (3.68, 2.23, 0.263), rock)
        p.cube((-6.72, -2.7, z + 0.148), (4.18, 1.95, 0.177), sky)
        p.cube((-5.07, -2.7, z + 0.264), (1.19, 1.93, 0.058), steel)
        for dy in (-0.36, 0.36):
            p.rod(
                (-10.611, -2.7 + dy, z - 2.97),
                (-10.596, -2.7 + dy, z + 1.09),
                0.034,
                silver,
            )
        for j in range(11):
            p.rod(
                (-10.61, -3.06, z - j * 0.279),
                (-10.61, -2.34, z - j * 0.279),
                0.019,
                silver,
            )
    p.cube((-9.56, -4.952, 1.955), (1.16, 1.18, 0.58), rock)
    p.cube((-8.06, -4.95, 2.29), (4.11, 0.851, 0.101), sky)
    tower_access(p)


def pool_hall():
    position = (144, 57, 0)
    tiles = masonry("Pool deck • golden porcelain", "b79773", "d9c49d", "f8f0df", (0.245, 0.245), 0.004, 0, 0.29)
    surf = masonry("Pool lining • cobalt mosaic", "2faed1", "8ddbe4", "76bac1", (0.127, 0.127), 0.002, 0, 0.19)
    deep = mat("Swim lane • royal blue", "155796", 0.29)
    sky = mat("Springboard • enamel", "549dc9", 0.41, 0.08)
    water = mat("Swimming pool • ripple glass", "0ab8e7", 0.105, 0.08, glass=0.395)
    pbsdf = water.node_tree.nodes.get("Principled BSDF")
    pbsdf.inputs["IOR"].default_value = 1.333
    pbsdf.inputs["Emission Color"].default_value = rgb("00b8fa")
    pbsdf.inputs["Emission Strength"].default_value = 0.29
    pbsdf.inputs["Transmission Weight"].default_value = 0.58
    pbsdf.inputs["Coat Weight"].default_value = 0.33
    tree = water.node_tree
    coord = tree.nodes.new("ShaderNodeTexCoord")
    coord.location = (-1050, -100)
    noise = tree.nodes.new("ShaderNodeTexNoise")
    noise.location = (-813, 5)
    noise.inputs["Scale"].default_value = 2.92
    noise.inputs["Roughness"].default_value = 0.49
    noise.inputs["Detail"].default_value = 3
    bump = tree.nodes.new("ShaderNodeBump")
    bump.location = (-471, -60)
    bump.inputs["Distance"].default_value = 0.045
    bump.inputs["Strength"].default_value = 0.51
    tree.links.new(coord.outputs["Object"], noise.inputs["Vector"])
    tree.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    tree.links.new(bump.outputs["Normal"], pbsdf.inputs["Normal"])
    tree.links.new(bump.outputs["Normal"], pbsdf.inputs["Coat Normal"])
    p = Part()
    for s in (-1, 1):
        p.cube((10.25 * s, 0, 0.819), (5.5, 42, 1.619), rock)
        p.cube((10.25 * s, 0, 1.644), (5.5, 42, 0.034), tiles)
        p.cube((7.496 * s, 0, 0.879), (0.055, 25.02, 1.44), surf)
        p.cube((0, s * 16.75, 0.819), (15, 8.5, 1.619), rock)
        p.cube((0, s * 16.75, 1.644), (15, 8.5, 0.034), tiles)
        p.cube((0, s * 12.491, 0.879), (15, 0.022, 1.44), surf)
        p.cube((7.706 * s, 0, 1.679), (0.468, 25, 0.107), rail)
        p.cube((0, s * 12.727, 1.679), (15.86, 0.483, 0.107), rail)
        for y in (-7.5, 7.5):
            p.cube((s * 7.706, y, 1.683), (0.47, 0.212, 0.109), red)
    p.cube((0, 0, 0.115), (15, 25, 0.13), surf)
    for i in range(6):
        x = -6.25 + 2.5 * i
        p.cube((x, 0, 0.181), (0.204, 21.17, 0.003), deep)
        for s in (-1, 1):
            p.cube((x, 10.594 * s, 0.183), (1.01, 0.194, 0.003), deep)
            p.cube((x, 12.473 * s, 0.897), (0.225, 0.01, 1.373), deep)
            p.cube((x, 12.463 * s, 0.89), (0.991, 0.019, 0.181), deep)
        # The front flange is tucked into the coping. The rear sits
        # directly on the tiled deck. Leave the diving surface untouched.
        p.profile([
            [(x + a, -12.95 + b, z) for a, b in arc_rect(w, d, r, 2)]
            for z, w, d, r in ((1.661, 0.46, 0.48, 0.049), (1.778, 0.46, 0.48, 0.049),
                               (1.8035, 0.412, 0.432, 0.036))
        ], silver)
        for dx in (-0.17, 0.17):
            for dy in (-0.167, 0.167):
                p.pole(x + dx, -12.95 + dy, 1.802, 1.809, 0.023, lead, 10)
                p.pole(x + dx, -12.95 + dy, 1.808, 1.819, 0.014, silver, 6)
        p.cube((x, -12.83, 1.931), (0.27, 0.246, 0.417), steel, (-0.34, 0, 0))
        # Moulded corners on both the enamel edging and inset toe board.
        # Keep the pitch and surfaces under the host mesh's grip strips.
        for y, z, w, d, h, m in (
            (-12.661, 2.169, 0.669, 0.623, 0.126, rail),
            (-12.66, 2.235, 0.593, 0.571, 0.023, sky),
        ):
            c, s = cos(-0.13), sin(-0.13)
            p.profile([
                [(x + a, y + b * c - dz * s, z + b * s + dz * c)
                 for a, b in arc_rect(w - 2 * t, d - 2 * t, 0.041 - t, 3)]
                for dz, t in ((-h / 2, 0), (h / 2 - 0.006, 0), (h / 2, 0.006))
            ], m)
        p.rod((x - 0.226, -12.671, 1.756), (x + 0.226, -12.671, 1.756), 0.024, silver)
    p.quad(
        (-7.496, -12.49, 1.535),
        (7.496, -12.49, 1.535),
        (7.496, 12.49, 1.535),
        (-7.496, 12.49, 1.535),
        water,
    )
    # Paired rolled ladder rails and submerged rungs.
    for sign in (-1, 1):
        for y in (-11.16, 11.16):
            for dy in (-0.343, 0.343):
                X = sign * 7.57
                # One bent tube with only two end caps, no seams at the elbows.
                first = len(p.f)
                rings = []
                for angle, base in [(0, 1.717), *((k * pi / 16, 2.167) for k in range(17)), (pi, 0.317)]:
                    rings.append([
                        (X + sign * r * cos(angle), y + dy + sign * 0.039 * sin(t), base + r * sin(angle))
                        for t in (j * pi / 5 for j in range(10))
                        for r in (0.28 + 0.039 * cos(t),)
                    ])
                p.profile(rings, silver)
                p.smooth.extend(range(first, len(p.f) - 2))
            for i in range(5):
                p.cube((sign * 7.29, y, 0.41 + i * 0.266), (0.155, 0.687, 0.038), silver)
    p.finish(aquatic, "Pool • mosaic basin, markers, ladders & six starting blocks", position)
    p = Part()
    diving_tower(p, sky)
    p.finish(aquatic, "Natatorium • two diving platforms and springboard", position, bev=0.014)

    # Paired galleries with daylight above the water.
    for z0, height, sill, spring, crown, material in [
        (1.63, 5.76, 2.41, 4.297, 5.16, rock),
        (5.76, 11.42, 6.563, 9.56, 10.52, cream),
    ]:
        p = Part()
        window(
            p,
            5.25,
            height,
            sill,
            spring,
            crown,
            depth=0.5,
            margin=0.631,
            base=z0,
            wall=material,
            trim=stone,
            frame=lead,
            columns=4,
            rows=1,
        )
        p.cube((2.62, 0, (height + z0) * 0.5), (0.319, 0.712, height - z0 - 0.005), cream)
        for k in (-1, 1):
            p.cube((k * 2.323, 0.31, crown - 0.59), (0.188, 0.141, 0.526), brass)
            p.cube((k * 2.323, 0.399, crown - 0.58), (0.141, 0.084, 0.412), light)
        row(
            p,
            aquatic,
            "Natatorium • arched sidelights",
            [((144 + side * 13, 38.625 + 5.25 * j, 0), side * pi / 2) for side in (-1, 1) for j in range(8)],
        )
    p = Part()
    for s in (-1, 1):
        p.cube((s * 13, 0, 0.813), (0.652, 42, 1.65), rock)
        p.cube((s * 13, 0, 5.813), (1.031, 42.51, 0.304), brass)
        p.cube((s * 13, 0, 5.593), (0.847, 42.31, 0.159), oak)
        p.cube((s * 13, 0, 11.35), (1.11, 42.75, 0.456), lead)
        p.cube((s * 10.625, 0, 11.507), (5.347, 42.1, 0.316), cream)
        p.cube((s * 10.625, 0, 11.743), (5.047, 42.1, 0.161), roof)
        for j in range(8):
            y = -18.375 + j * 5.25
            p.cube((s * 12.432, y, 5.804), (0.121, 1.099, 0.239), light)
            p.cube((s * 10.381, y, 11.285), (0.426, 2.48, 0.109), light)
        # Stop the south plinth at the jambs. The stair landing meets
        # the pool tiles here, 51 mm below the top of the stonework.
        if s < 0:
            for side in (-1, 1):
                p.cube((side * (13.185 + 1.86) / 2, -21, 0.852), (13.185 - 1.86, 0.52, 1.712), rock)
        else:
            p.cube((0, 21, 0.852), (26.37, 0.52, 1.712), rock)
        p.cube((0, s * 21, 5.755), (26.44, 0.72, 0.325), brass)
        p.cube((0, s * 21, 11.445), (26.84, 0.86, 0.463), lead)
        for x in (-11.49, 11.49):
            p.cube((x, s * 21, 6.52), (3.02, 0.491, 9.92), cream)
        window_end = Part()
        window(
            window_end,
            20,
            11.39,
            6.457,
            8.784,
            10.563,
            depth=0.47,
            base=5.879,
            margin=0.623,
            wall=cream,
            trim=brass,
            frame=steel,
            columns=15,
            rows=1,
        )
        window_end.finish(aquatic, "Pool • end fanlight", (144, 57 + s * 21, 0))
        p.cube((0, s * 21, 5.279), (20, 0.46, 0.732), cream)
        for j in range(17):
            x = (j - 8) * 1.235
            if abs(x) < 1.99 and s < 0:
                continue
            p.cube((x, s * 21, 3.281), (1.236, 0.02, 3.29), glass)
            for dx in (-0.604, 0.604):
                p.cube((x + dx, s * 21, 3.281), (0.029, 0.114, 3.29), steel)
            p.cube((x, s * 21, 4.591), (1.236, 0.114, 0.097), steel)
        for x in (-1.86, 1.86):
            p.cube((x, s * 21, 3.31), (0.164, 0.343, 3.34), lead)
    p.cube((0, -21, 4.739), (3.74, 0.29, 0.367), brass)
    p.cube((0, -21.96, 1.624), (8.09, 2.16, 0.066), rock)
    steps(p, (0, -26.28), 8, 0.322, 0.163, 10, 0.029)
    for x in (-3.91, 3.91):
        p.rod((x, -26.18, 1.171), (x, -23, 2.726), 0.044, steel)
        for i in range(5):
            p.pole(x, -26.13 + 0.764 * i, 0.188 + 0.371 * i, 1.189 + 0.371 * i, 0.039, silver)
    p.cube((0, -22.19, 4.747), (8.11, 2.94, 0.213), roof)
    p.finish(aquatic, "Natatorium • access and end walls", position)
    p = Part()

    def dome(x):
        return 11.756 + 2.535 * sqrt(max(0, 1 - (x / 8.31) ** 2))

    arch_panel(p, 0, 42.166, -8.21, 8.21, dome, lambda x: dome(x) + 0.04, glass, 56)
    for y in (-21, 21):
        arch_panel(p, y, 0.22, -8.188, 8.188, lambda x: 11.657, dome, cream, 44)
    for i in range(33):
        y = -21 + 42 * i / 32
        if i % 4 == 0:
            arch_panel(p, y, 0.176, -8.31, 8.31, lambda x: dome(x) - 0.18, lambda x: dome(x) + 0.136, steel, 56)
        else:
            arch_panel(p, y, 0.083, -8.31, 8.31, lambda x: dome(x) - 0.039, lambda x: dome(x) + 0.084, rail, 56)
    for j in range(17):
        x = 8.2 * sin(pi * (j / 16 - 0.5))
        p.cube((x, 0, dome(x)), (0.092, 42.08, 0.148), rail)
    p.finish(aquatic, "Natatorium • barrel skylight and mullions", position)
    for y in (44, 57, 70):
        luminaire(aquatic, "Pool hall bounce", (144, y, 10.96), 1500, 8)
