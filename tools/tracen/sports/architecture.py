"""Reusable masonry, windows, drapery and emblems for sports buildings."""

import math
from math import cos, pi, sin, sqrt, tau

from sports.site import brass, brick, cream, glass, gold, mat, rail, rgb


def masonry(label, a, b, joint, size, width, offset=0.5, gloss=0.48, strength=0.002, jitter=0.3):
    """Metric courses in object XY. Every linked floor keeps its own bond origin."""
    m = mat(label, a, gloss)
    tree = m.node_tree
    p = tree.nodes.get("Principled BSDF")
    coord = tree.nodes.new("ShaderNodeTexCoord")
    coord.location = (-1080, 80)
    brick_node = tree.nodes.new("ShaderNodeTexBrick")
    brick_node.location = (-790, 80)
    brick_node.offset = offset
    for name, value in [
        ("Color1", rgb(a)),
        ("Color2", rgb(b)),
        ("Mortar", rgb(joint)),
        ("Scale", 1.0),
        ("Mortar Size", width),
        ("Mortar Smooth", 0.48),
        ("Brick Width", size[0]),
        ("Row Height", size[1]),
        ("Bias", jitter),
    ]:
        brick_node.inputs[name].default_value = value
    tree.links.new(coord.outputs["Object"], brick_node.inputs["Vector"])
    tree.links.new(brick_node.outputs["Color"], p.inputs["Base Color"])
    relief = tree.nodes.new("ShaderNodeBump")
    relief.location = (-412, -178)
    relief.invert = True
    relief.inputs["Strength"].default_value = 0.35
    relief.inputs["Distance"].default_value = strength
    tree.links.new(brick_node.outputs["Fac"], relief.inputs["Height"])
    tree.links.new(relief.outputs["Normal"], p.inputs["Normal"])
    return m


def arch_panel(p, y, d, x0, x1, low, high, m, n=20):
    """Curvilinear transom or solid extruded tympanum."""
    slices = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        a, b = low(x), high(x)
        slices.append([(x, y - d * 0.5, a), (x, y + d * 0.5, a), (x, y + d * 0.5, b), (x, y - d * 0.5, b)])
    p.profile(slices, m)


def emblem(p, center, r):
    x, y, z = center
    slices = []
    for j in range(49):
        a = pi * (0.24 + 1.52 * j / 48)
        w = r * (0.117 + 0.049 * sin(j * pi / 48))
        slices.append(
            [
                (x + s * sin(a), y + t, z + s * cos(a))
                for s, t in [(r - w, 0.029), (r - w, -0.029), (r + w, -0.029), (r + w, 0.029)]
            ]
        )
    p.profile(slices, gold)
    for j in (3, 8, 13, 18, 30, 35, 40, 45):
        a = pi * (0.24 + 1.52 * j / 48)
        X, Z = x + r * sin(a), z + r * cos(a)
        p.rod((X, y - 0.031, Z), (X, y - 0.044, Z), r * 0.051, brass, 12)
    for s in (-1, 1):
        p.cube((x + s * r * 0.674, y, z + r * 0.728), (r * 0.45, 0.093, r * 0.18), gold, (0, s * 0.73, 0))


def window(
    p,
    width,
    height,
    sill,
    spring,
    crown,
    *,
    depth=0.42,
    margin=0.58,
    wall=brick,
    trim=cream,
    frame=rail,
    columns=3,
    rows=3,
    base=0,
    clear=glass,
):
    """A through-opening with a built-up surround and individual transom bars."""
    w = width * 0.5 - margin
    h = crown - spring
    if h <= 0 or w <= 0:
        raise ValueError("arched light needs a positive radius and width")

    def top(x):
        return spring + h * sqrt(max(0, 1 - (x / w) ** 2))

    for side in (-1, 1):
        p.cube((side * (w + margin * 0.5), 0, (height + base) / 2), (margin, depth, height - base), wall)
        p.cube((side * w, 0, (sill + spring) * 0.5), (0.116, depth + 0.12, spring - sill), trim)
        p.cube((side * (w - 0.063), 0, (sill + spring) * 0.5), (0.066, 0.125, spring - sill), frame)
    if sill > base:
        p.cube((0, 0, (base + sill) * 0.5), (2 * w, depth, sill - base), wall)
    p.cube((0, 0, sill), (2 * w + 0.36, depth + 0.21, 0.132), trim)
    arch_panel(p, 0, depth, -w, w, top, lambda x: height, wall, 24)
    arch_panel(
        p, 0, depth + 0.113, -w - 0.002, w + 0.002, lambda x: top(x) - 0.015, lambda x: top(x) + 0.156, trim, 24
    )
    arch_panel(p, 0, 0.125, -w + 0.0015, w - 0.0015, lambda x: top(x) - 0.091, top, frame, 24)
    arch_panel(p, 0, 0.017, -w + 0.003, w - 0.003, lambda x: sill + 0.01, top, clear, 24)
    for j in range(1, columns):
        x = w * (j * 2 / columns - 1)
        p.cube((x, 0, (sill + top(x)) * 0.5), (0.056, 0.106, top(x) - sill), frame)
    for j in range(1, rows + 1):
        z = sill + j * (spring - sill) / rows
        p.cube((0, 0, z), (2 * w, 0.105, 0.057), frame)


def drape(p, lo, hi, y, bottom, top, depth, m, cycles=9, cinch=0.0):
    """Gathered fabric, narrower at the tie-back."""
    nx = cycles * 8
    nz = 10
    verts = []
    faces = []
    for i in range(nx + 1):
        t = i / nx
        for j in range(nz + 1):
            u = j / nz
            gather = cinch * math.exp(-(((u - 0.37) * 6) ** 2))
            x = lo + (hi - lo) * (t + (0.5 - t) * gather)
            f = sin(t * cycles * tau + 0.16 * sin(t * 21) + 0.12 * cos(u * 7))
            Y = y + depth * f * (1 - 0.6 * gather)
            Z = bottom + (top - bottom) * u + 0.024 * f
            verts.append((x, Y, Z))
            k = i * (nz + 1) + j
            if i and j:
                faces.append((k - 1, k, k - nz - 1, k - nz - 2))
    p.add(verts, faces, m, range(len(faces)))
