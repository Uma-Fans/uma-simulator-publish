"""Door leaves in Blender local metres, matched to the campus builders.

A group is one interaction. A leaf specifies the modelled centre, its width
axis, a vertical pivot and the motion from the authored pose to the other end.
Keep whole connected parts (including handles and bevels) inside each envelope.
"""

from math import cos, pi, sin

SIDES = (-1, 1)


def leaf(x, y, base, width, height, yaw=0, *, pivot=None, turn=0, travel=(0, 0), scale=1, bounds=None):
    return {
        "center": [x, y, base + height / 2],
        "size": [width, height],
        "yaw": yaw,
        "pivot": pivot or (x, y),
        "turn": turn,
        "travel": travel,
        "scale": scale,
        "bounds": bounds,
    }


def inward(x, y, base, half, length, height, direction=1, thickness=0.19):
    """Pair parked perpendicular to the wall, as in school.make_bay."""
    for s in SIDES:
        u = x + s * half
        yield leaf(
            u,
            y + direction * length / 2,
            base,
            length,
            height,
            90,
            pivot=(x + s * length, y),
            turn=s * direction * 90,
            bounds=(
                u - thickness,
                u + thickness,
                min(y, y + direction * length) - 0.03,
                max(y, y + direction * length) + 0.03,
                base - 0.04,
                base + height + 0.04,
            ),
        )


def bedroom(x, y, z, angle):
    # residences.partition, including the raised panels, handle and hinge pins.
    c, s = cos(angle), sin(angle)
    u, v = x + c * 0.546, y + s * 0.546
    a, b = u + s * 0.559, v - c * 0.559
    dx, dy = (0.16, 0.57) if abs(c) > 0.5 else (0.57, 0.16)
    return leaf(
        a,
        b,
        z + 0.008,
        1.121,
        2.258,
        90 + round(angle * 180 / pi),
        pivot=(u, v),
        turn=-90,
        bounds=(a - dx, a + dx, b - dy, b + dy, z, z + 2.275),
    )


def pocket(x, y, base, width, top, side_wall=False):
    # west_fixtures.wall models just the exposed ends in the side pockets.
    # Extend the remainder of each panel as it comes out of its pocket.
    for s in SIDES:
        u = s * width * 0.414
        a, b = (x + 0.053, y + u) if side_wall else (x + u, y - 0.053)
        d = -s * width * 0.164
        dx, dy = (0.19, width * 0.093) if side_wall else (width * 0.093, 0.19)
        yield leaf(
            a,
            b,
            base,
            width * 0.18,
            top - 0.32,
            90 if side_wall else 0,
            travel=(0, d) if side_wall else (d, 0),
            scale=0.5 / 0.18,
            bounds=(a - dx, a + dx, b - dy, b + dy, base - 0.002, base + top - 0.318),
        )


def layout(obj):
    name = obj.name
    if "Floor partitions, bedroom doors" in name:
        for level in range(4):
            z = 0.45 + level * 3.5
            for s in SIDES:
                if level:
                    for b in (1, 2):
                        yield "room", [bedroom(s * 5.2 * b, 5.53, z, 0)]
                for i in range(5):
                    yield "room", [bedroom(s * 8.746, 10.5 + 5 * i, z, s * pi / 2)]
            for i in (0, 2, 3, 4, 5):
                yield "room", [bedroom((i - 2.5) * 13 / 3, 34.88, z, pi)]
        yield "garden", inward(0, 7.98, 0.45, 1.065, 1.004, 2.32)
    elif name.startswith("Wash suite   /   screened stall"):
        yield (
            "stall",
            [
                leaf(
                    0,
                    -0.796,
                    0.1685,
                    1.409,
                    2.071,
                    pivot=(-0.7045, -0.796),
                    turn=-90,
                    bounds=(-0.707, 0.707, -0.924, -0.763, 0.16, 2.25),
                )
            ],
        )
    elif "Bath   /   shower, WC" in name:
        for s in SIDES:
            x = s * 1.823
            yield (
                "bath",
                [
                    leaf(
                        x,
                        2.024,
                        0.2315,
                        0.445,
                        1.947,
                        travel=(-s * 0.38, 0),
                        scale=1.12 / 0.445,
                        bounds=(x - 0.25, x + 0.25, 1.973, 2.063, 0.12, 2.26),
                    )
                ],
            )
    elif "Entrance, balconies and barrel vault" in name:
        yield "residence", inward(0, -2.12, 0.46, 1.046, 1.06, 2.514)
    elif name.startswith("Panel door   /   open leaf"):
        s = 1 if obj.location.x > 0 else -1
        yield "main", [leaf(0, 0, 0.08, 1.24, 2.96, pivot=(s * 0.62, -0.058), turn=s * 83.7)]
    elif name.startswith("Bay   /   "):
        # Only entrance variants contain the tall opened timber panel.
        if any(abs(v.co.x - 1.09) < 0.001 and abs(v.co.y - 1.145) < 0.001 for v in obj.data.vertices):
            yield "wing", inward(0, 0.021, 0.093, 1.048, 1.124, 2.594, thickness=0.15)
    elif name.startswith("Corridor   /   sliding entry"):
        yield (
            "classroom",
            [
                leaf(
                    x,
                    -0.161,
                    0.024,
                    0.878,
                    2.7,
                    travel=(-s * 0.807, 0),
                    bounds=(x - 0.445, x + 0.445, -0.25, -0.113, 0.015, 2.73),
                )
                for s in SIDES
                for x in [-3.873 + s * 1.246]
            ],
        )
    elif name.startswith("Stores   /   under-stair doors"):
        yield (
            "stores",
            [
                leaf(
                    x,
                    0,
                    0.022,
                    0.996,
                    2.226,
                    pivot=(x + s * 0.498, 0),
                    turn=s * 92,
                    bounds=(x - 0.501, x + 0.501, -0.22, 0.055, 0.016, 2.25),
                )
                for s, x in zip(SIDES, (0.846, 1.85))
            ],
        )
    elif "glazed service door" in name or name.startswith("West terrace   /   glazed door"):
        yield (
            "roof",
            [
                leaf(
                    0,
                    -0.253,
                    0.059,
                    1.362,
                    2.379,
                    pivot=(-0.662, -0.3),
                    turn=-96,
                    bounds=(-0.697, 0.684, -0.54, -0.21, 0.05, 2.48),
                )
            ],
        )
    elif name.startswith("North doors   /   shelter"):
        yield "dining", inward(0, 0.0845, 0.18, 1.048, 1.077, 2.73)
    elif name.startswith("Round bay   /   segment") and any(
        abs(v.co.x - 0.948) < 0.001 for v in obj.data.vertices
    ):
        yield (
            "french",
            [
                leaf(
                    s * 0.475,
                    0,
                    0.278,
                    0.95,
                    3.002,
                    pivot=(s * 0.95, 0),
                    turn=s * 97,
                    bounds=(min(0, s * 0.953), max(0, s * 0.953), -0.16, 0.16, 0.27, 3.29),
                )
                for s in SIDES
            ],
        )
    elif name.startswith("Oak servery"):
        for s in SIDES:
            x = -0.643 + s * 1.59
            yield (
                "kitchen",
                [
                    leaf(
                        x,
                        4.56,
                        0.2615,
                        0.998,
                        2.343,
                        pivot=(x - s * 0.499, 4.43),
                        turn=-s * 92,
                        bounds=(x - 0.501, x + 0.501, 4.25, 4.68, 0.253, 2.61),
                    )
                ],
            )
    elif name.startswith("Palm house   /   iron"):
        for side in SIDES:
            yield (
                "greenhouse",
                [
                    leaf(
                        s * 1.65,
                        side * 4.112,
                        0.06,
                        1.142,
                        2.42,
                        travel=(-s * 1.079, 0),
                        bounds=(
                            s * 1.65 - 0.60,
                            s * 1.65 + 0.60,
                            side * 4.12 - 0.1,
                            side * 4.12 + 0.1,
                            0.05,
                            2.49,
                        ),
                    )
                    for s in SIDES
                ],
            )
    elif name.startswith("Gymnasium • locker runs"):
        yield "gym", inward(0, -21.02, 0.043, 2.03, 1.88, 2.944)
    elif name.startswith("Barrel hall • salmon"):
        for s in SIDES:
            yield "rehearsal", inward(0, s * 9.898, 0.08, 1.376, 1.32, 2.49, -s)
    elif name.startswith("Aquatics • starting grips"):
        yield "pool", inward(144, 36.0045, 1.69, 1.759, 1.803, 2.54)
    elif name.startswith("Fitness • louvred screens"):
        yield "fitness", inward(167.5, 29.022, 0.08, 1.097, 1.18, 2.37)
    elif name.startswith("Under the promenade • open sliding"):
        yield (
            "equipment",
            [
                leaf(
                    15.53,
                    200.327,
                    0.051,
                    1.94,
                    2.36,
                    travel=(-2, 0),
                    bounds=(14.55, 16.51, 200.12, 200.38, 0.045, 2.42),
                )
            ],
        )
    elif name.startswith("Open access gates"):
        yield "pitch", inward(4.215, 0, 0.18, 1.905, 2.02, 2.24)
    elif name.startswith("Gate • open carriage"):
        yield "gate", [leaf(2.92, 0, 0.045, 5.88, 1.37, travel=(-5.06, 0))]
    elif name.startswith("Entry   /   folded leaves"):
        # Both halves unfold from the same jamb. The second follows the elbow.
        yield (
            "coach",
            [
                leaf(
                    x,
                    0.891,
                    0.262,
                    0.565,
                    2.537,
                    90,
                    pivot=(x, 1.174),
                    turn=90 if i == 0 else -90,
                    travel=(0, 0) if i == 0 else (1.056, 0),
                    bounds=(x - 0.036, x + 0.036, 0.59, 1.2, 0.25, 2.81),
                )
                for i, x in enumerate((4.086, 4.16))
            ],
        )
    elif name.startswith("Pavilion and stair"):
        yield "pavilion", pocket(0, -4.316, 0.249, 2.314, 2.79)
    elif name.startswith("Cypress wing"):
        yield "club", pocket(-0.972, -3.138, 0.4815, 2.033, 2.609)
        yield "club", pocket(0.231, 2.164, 3.76, 1.526, 2.715, True)
    elif name.startswith("Club porch"):
        yield "club", pocket(4.523, -1.45, 0.4815, 3.263, 2.708)
    elif name.startswith("Tool shed"):
        yield "shed", pocket(-7.484, -2.798, 0.142, 2.173, 2.309)


def roof_inserts(obj):
    """Replace solid roof pavilion blocks with walls around a short landing.

    Builder coordinates are in metres. The door on the east pavilion is on
    the +X side, offset along Y. The west pavilion opens toward -Y.
    """
    name = obj.name
    if "glazed service door" in name or name.startswith("West terrace   /   glazed door"):
        # Solid iron backing becomes the frame header.
        yield {
            "bounds": (-0.761, 0.761, -0.251, 0.009, -0.001, 2.556),
            "minimum_size": (1.51, 0.25, 2.54),
            "boxes": [(0, -0.121, 2.5, 1.52, 0.258, 0.11)],
        }
        return
    if name.startswith("Roof stairwell   /   access ladder"):
        east, width, depth, height, opening = True, 4.179, 4.386, 3.224, 0.567
    elif name.startswith("West terrace   /   access enclosure"):
        east, width, depth, height, opening = False, 2.773, 3.921, 2.99, 0
    else:
        return
    half, front = width / 2, -depth / 2
    boxes = []

    def wall(x, y, z, w, d, h):
        boxes.append((-y, x, z, d, w, h) if east else (x, y, z, w, d, h))

    wall(0, -front - 0.09, height / 2, width, 0.18, height)
    for s in SIDES:
        wall(s * (half - 0.09), 0, height / 2, 0.18, depth - 0.36, height)
        edge = opening + s * 0.68
        wall((s * half + edge) / 2, front + 0.09, height / 2, half - s * edge, 0.18, height)
    wall(opening, front + 0.09, (height + 2.52) / 2, 1.36, 0.18, height - 2.52)
    x, y = (depth / 2, half) if east else (half, depth / 2)
    yield {
        "bounds": (-x - 0.01, x + 0.01, -y - 0.01, y + 0.01, -0.01, height + 0.01),
        "minimum_size": (2 * x - 0.01, 2 * y - 0.01, height - 0.01),
        "boxes": boxes,
    }
