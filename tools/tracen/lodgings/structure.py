"""Openings, staircases, decks and partitions for each house."""

from math import cos, pi, sin

from craft import Mesh, bronze, gold, ivory, lime, oak, shade, teak
from joinery import Form
from lodgings.facades import window
from lodgings.site import (
    ash,
    boards,
    bronzed,
    cedar,
    dove,
    ink,
    jamb,
    join,
    moss,
    nightlight,
    plaster,
    plinth,
    repeat,
    ribbon,
    rice,
    sage_moss,
    soft,
    steel,
    stories,
    terrazzo,
    zinc,
)


def window_wall(m, width, opening, low, high, return_end):
    """One masonry shell with four reveals, without buried box ends."""
    left, right = -width / 2, width / 2
    u, v = -opening / 2, opening / 2
    # The front and back both retain four uninterrupted panels. Bridge
    # only the outer perimeter and the reveal around the sash.
    outline = [
        (left, 0), (u, 0), (v, 0), (right, 0),
        (right, 3.289), (v, 3.289), (u, 3.289), (left, 3.289),
        (u, low), (u, high), (v, high), (v, low),
    ]
    faces = [(0, 1, 6, 7), (2, 3, 4, 5), (1, 2, 11, 8), (9, 10, 5, 6)]
    faces += [tuple(i + 12 for i in reversed(face)) for face in faces]
    for a, b in ((0, 8), (8, 12)):
        for i in range(a, b):
            # Side walls stop against the inside of the continuous rear
            # wall. Leave out the buried face at the butt joint.
            if (return_end == 1 and i == 3) or (return_end == -1 and i == 7):
                continue
            j = i + 1 if i + 1 < b else a
            faces.append((i, i + 12, j + 12, j))
    vertices = [
        (x - return_end * 0.21 if x == return_end * right else x, y, z)
        for y in (0, 0.21) for x, z in outline
    ]
    m.add(plaster, vertices, faces)


def pane_wall(m, x, y, z, w, rotation, wide=1.72, low=0.88, high=2.47, *, return_end=0):
    bay = Mesh()
    window_wall(bay, w, wide, low, high, return_end)
    window(bay, 0, 0.087, low, wide, high - low, soft, ivory, drip=True)
    bay.box(ash, 0, 0.194, low - 0.032, wide + 0.161, 0.199, 0.069)
    bay.box(jamb, 0, -0.036, high + 0.049, wide + 0.205, 0.18, 0.087)
    bay.box(plinth, 0, -0.028, 3.198, w - 0.01, 0.116, 0.045)
    bay.box(ribbon, 0, 0.036, 3.346, w - 0.008, 0.38, 0.197)
    bay.box(jamb, 0, 0.071, 3.469, w - 0.014, 0.31, 0.049)
    bay.box(cedar, 0, 0.217, 0.063, w - 0.012, 0.029, 0.118)
    join(m, bay, x, y, z, rotation)


def partition(m, x, y, z, width, rotation=0, number=0, leaf=True):
    """Room-entry wall with a recessed number tile and a working clear opening."""
    a = Mesh()
    for s in (-1, 1):
        w = (width - 1.24) / 2
        a.box(dove, s * (0.62 + w / 2), 0, 1.65, w, 0.142, 3.3)
        a.box(moss, s * (0.62 + w / 2), 0.079, 0.554, w - 0.014, 0.022, 0.781)
        a.box(teak, s * (0.62 + w / 2), 0.084, 0.107, w - 0.007, 0.05, 0.209)
        a.box(cedar, s * (0.62 + w / 2), 0.102, 0.95, w - 0.006, 0.079, 0.051)
        a.box(oak, s * 0.62, 0, 1.179, 0.103, 0.22, 2.359)
        a.box(ash, s * 0.616, 0.108, 1.17, 0.078, 0.033, 2.354)
    a.box(dove, 0, 0, 2.815, 1.246, 0.142, 0.973)
    a.box(cedar, 0, 0.008, 2.36, 1.491, 0.239, 0.127)
    a.box(rice, 0, 0.138, 2.51, 1.51, 0.053, 0.089)
    if leaf:
        a.box(cedar, 0.546, -0.559, 1.137, 0.073, 1.121, 2.258)
        for h, span in [(0.584, 0.86), (1.627, 0.873)]:
            a.box(oak, 0.505, -0.576, h, 0.028, 0.923, span)
            a.box(cedar, 0.488, -0.576, h, 0.019, 0.849, span - 0.075)
        a.rod(gold, (0.41, -0.969, 1.017), (0.661, -0.969, 1.017), 0.024, 9)
        a.rod(gold, (0.41, -0.969, 1.017), (0.41, -0.806, 1.017), 0.018, 8)
        for h in (0.213, 1.1, 2.106):
            a.rod(bronze, (0.591, -0.024, h - 0.054), (0.591, -0.024, h + 0.054), 0.018, 7)
    # Seven-segment room numerals beside the jambs, inlaid in dark bronze.
    if number:
        a.box(teak, -0.936, 0.122, 1.511, 0.374, 0.057, 0.222)
        a.box(bronze, -0.936, 0.157, 1.511, 0.352, 0.022, 0.206)
        a.box(ink, -0.936, 0.173, 1.511, 0.334, 0.014, 0.176)
        masks = [0x77, 0x24, 0x5D, 0x6D, 0x2E, 0x6B, 0x7B, 0x25, 0x7F, 0x6F]
        for i, digit in enumerate(str(number)):
            for j, (u, v) in enumerate([(0, 2), (-1, 1), (1, 1), (0, 0), (-1, -1), (1, -1), (0, -2)]):
                if masks[int(digit)] & (1 << j):
                    a.box(
                        rice,
                        -0.835 - 0.101 * i - 0.027 * u,
                        0.183,
                        1.511 + 0.028 * v,
                        0.008 if u else 0.058,
                        0.009,
                        0.056 if u else 0.009,
                    )
    join(m, a, x, y, z, rotation)


def staircase(m, x, y, z, half, run, landing, angle, last=False, *, open_sides=False, nosing=0.0105):
    """Local origin is the floor landing, looking along -Y to the intermediate landing."""
    a = Mesh()
    if not last:
        a.slab(boards, -half, half, -run - landing, -run, 1.551, 1.75)
        outer = half - 0.068
        v = -run - landing + 0.082
        for s in (-1, 1):
            for j in range(10):
                h = 0.175 * (j + 1) + (1.75 if s == 1 else 0)
                yy = (j + 0.5) * run / 10
                if s < 0:
                    yy = run - yy
                u = s * half * 0.504
                q = yy - run
                # Only the maple nosing projects beyond the riser.
                a.box(oak, u, q, h - 0.157, half * 0.989, run * 0.1, 0.309)
                a.box(ash, u, q, h - 0.011, half * 0.994, run * 0.1 + 2 * nosing, 0.024)
                a.box(ink, u, q - s * run * 0.039, h - 0.002, half * 0.962, 0.013, 0.005)
                for px in (s * 0.063, s * outer):
                    if j in (0, 9):
                        a.box(teak, px, q, h + 0.4625, 0.066, 0.065, 0.925)
                        a.box(gold, px, q, h + 0.842, 0.072, 0.072, 0.02)
                    else:
                        a.box(cedar, px, q, h + 0.4625, 0.034, 0.039, 0.925)
            start = -run * (0.05 if s < 0 else 0.95)
            top = 0.175 + 0.925 + (1.75 if s > 0 else 0)
            for px in (s * 0.063, s * outer):
                a.rod(teak, (px, start, top), (px, start + s * 0.9 * run, top + 9 * 0.175), 0.038, 10)
            if open_sides:
                # The front half-landing overlooks the circulation aisles.
                # Return the window rail to the newel on each flight.
                px = s * outer
                end = -run * 0.95
                a.slab(teak, px - 0.039, px + 0.039, v, end, 2.640, 2.710)
                for i in range(1, 10):
                    a.box(cedar, px, v + i * (end - v) / 10, 2.203, 0.037, 0.037, 0.919)
        # An ascending horseshoe returns between the newels. Its path
        # rises by one tread and matches the rakes at both tangencies.
        bend = Form()
        points = []
        for i in range(13):
            t = i / 12
            blend = t + (1 - pi * 0.063 / (run / 10)) * t * (1 - t) * (2 * t - 1)
            points.append((-0.063 * cos(pi * t), -0.95 * run - 0.063 * sin(pi * t), 2.675 + 0.175 * blend))
        bend.pipe(teak, points, 0.038)
        join(a, bend)
        a.box(teak, 0, v, 2.675, half * 2, 0.079, 0.069)
        for i in range(17):
            a.box(cedar, (i - 8) * outer / 8, v, 2.203, 0.037, 0.037, 0.919)
    # The top floor has a rail across the unused ascending side.
    if last:
        a.box(teak, -half * 0.5, 0, 0.943, half, 0.079, 0.073)
        for j in range(9):
            a.box(cedar, -(j + 0.5) * half / 9, 0, 0.466, 0.038, 0.043, 0.929)
    join(m, a, x, y, z, angle)


def decks(m, z, level):
    # Open both stairwells through three successive upper floors.
    def floor(x1, x2, y1, y2, finish=boards):
        # Set the occupied edge inside the external plaster return.
        def recess(x):
            if abs(x) > 12.98:
                return 12.961 if x > 0 else -12.961
            return x

        m.slab(finish, recess(x1), recess(x2), min(y1, 38.957), min(y2, 38.957), z - 0.211, z)

    for side in (-1, 1):
        floor(side * 1.226, side * 13, 0, 5.58)
        floor(side * 7.8, side * 13, -0.5, 0)
        floor(side * 6.835, side * 13, 8.012, 32.988)
    floor(-2.61, 2.61, -2.164, 0)
    floor(-1.226, 1.226, 4.58, 5.58)
    if level == 0:
        floor(-1.226, 1.226, 0, 4.58)
    floor(-13, 13, 5.58, 8.012)
    floor(-13, 13, 32.988, 34.88)
    floor(-13, -8.668, 34.88, 39, terrazzo)
    floor(-4.332, 0, 34.88, 39, terrazzo)
    floor(0, 8.668, 34.88, 39)
    floor(8.668, 13, 34.88, 39, terrazzo)
    if level == 0:
        floor(-8.668, -4.332, 34.88, 39)
    if level:
        for s in (-1, 1):
            m.box(teak, 1.242 * s, 2.266, z + 0.968, 0.086, 4.571, 0.076)
            m.box(cedar, 1.242 * s, 2.266, z + 0.106, 0.056, 4.575, 0.102)
            for i in range(29):
                m.box(cedar, 1.238 * s, 0.063 + 0.158 * i, z + 0.471, 0.035, 0.038, 0.944)
        for i in range(15):
            m.box(teak, (i - 7) * 0.167, -0.028, z + 0.483, 0.035, 0.055, 0.965)
        m.box(teak, 0, -0.028, z + 0.966, 2.484, 0.081, 0.085)
    # Ten millimetres on the longer flight keeps the capsule supported
    # as it rolls onto the seventh tread at a 100 mm stride per tick.
    staircase(m, 0, 4.58, z, 1.226, 3.037, 1.543, 0, level == 3, open_sides=True, nosing=0.010)
    staircase(m, -6.5, 34.88, z, 2.068, 2.605, 1.303, pi, level == 3)


def structure():
    frame = Mesh()
    walls = Mesh()
    stairs = Mesh()
    for level, z in enumerate(stories):
        decks(stairs, z, level)
        # Front range of bedrooms and ground-floor lounge and refectory.
        for side in (-1, 1):
            walls.box(dove, side * 2.571, 2.773, z + 1.646, 0.161, 5.55, 3.299)
            if level:
                walls.box(dove, side * 7.8, 2.558, z + 1.647, 0.141, 6.014, 3.292)
                for b in (1, 2):
                    partition(
                        walls,
                        side * 5.2 * b,
                        5.53,
                        z,
                        5.154 if b == 2 else 5.2,
                        0,
                        100 * (level + 1) + int(2.5 + side * (b - 0.5)),
                    )
            else:
                partition(walls, side * 7.8, 5.53, z, 10.352, leaf=False)
            # Corner daylight in each outer room and a window at the end of the corridor.
            for yy, w in [(1.335, 3.67), (4.19, 2.04), (6.605, 2.79)]:
                pane_wall(frame, 13 * side, yy, z, w, side * pi / 2, 1.23 if w > 2.2 else 0.714)
            # Five rooms off each side of the ring. Each has an exterior window.
            for i in range(5):
                y = 10.5 + i * 5
                pane_wall(frame, 13 * side, y, z, 5, side * pi / 2, 1.936)
                pane_wall(frame, 6.817 * side, y, z, 5, -side * pi / 2, 3.391, 0.595, 2.624)
                partition(
                    walls, side * 8.746, y, z, 4.966, side * pi / 2, 100 * (level + 1) + 5 + i + 5 * int(side < 0)
                )
            # The cross walls meet the 211 mm slab at its soffit.
            for i in range(6):
                walls.box(dove, side * 10.828, 8 + 5 * i, z + 1.6445, 4.031, 0.137, 3.289)
            # Keep the lower sill (84 mm deep vertically) above the 1.722 m
            # shower tile. No cut or change to the bathroom door assembly.
            pane_wall(frame, 13 * side, 36, z, 6, side * pi / 2, 1.416, low=1.82, return_end=side)
        # Windowed links and doors from both ends of the courtyard.
        for y, ang in [(8, pi), (33, 0)]:
            for s in (-1, 1):
                pane_wall(frame, s * 4.568, y, z, 4.49, ang, 2.886, 0.652, 2.622)
            if not level and y == 8:
                for s in (-1, 1):
                    walls.box(dove, s * 1.694, 7.898, z + 1.629, 1.257, 0.207, 3.291)
                    walls.box(oak, s * 1.052, 7.864, z + 1.173, 0.128, 0.254, 2.391)
                    walls.box(soft, s * 1.065, 8.482, z + 1.131, 0.052, 0.871, 2.164)
                    for k in (-1, 1):
                        walls.box(cedar, s * 1.065, 8.482 + k * 0.462, z + 1.158, 0.073, 0.068, 2.31)
                    for h in (0.089, 1.123, 2.243):
                        walls.box(cedar, s * 1.065, 8.482, z + h, 0.081, 1.003, 0.092)
                    walls.rod(bronze, (s * 0.977, 8.836, z + 0.94), (s * 0.977, 8.836, z + 1.326), 0.023)
                    for h in (0.967, 1.305):
                        walls.rod(bronze, (s * 0.977, 8.836, z + h), (s * 1.065, 8.836, z + h), 0.014, 9)
                walls.box(plaster, 0, 7.894, z + 2.824, 2.177, 0.21, 0.938)
                walls.box(oak, 0, 7.895, z + 2.355, 2.333, 0.277, 0.13)
            else:
                pane_wall(frame, 0, y, z, 4.646, ang, 2.997, 0.62, 2.619)
        # Rear wash suites, laundry, study, kitchen and second set of stairs.
        for i in range(6):
            x = (i - 2.5) * 13 / 3
            pane_wall(frame, x, 39, z, 13 / 3, pi, 2.162, 1.451 if i in (0, 5) else 0.863, 2.511)
            if i != 1:
                partition(
                    walls, x, 34.88, z, 13 / 3 - 0.032 if i in (0, 5) else 13 / 3, pi, 100 * (level + 1) + 15 + i
                )
            if i > 0:
                walls.box(dove, x - 13 / 6, 36.842, z + 1.65, 0.152, 3.932, 3.3)
        for x in (-2.5, 2.5):
            walls.box(ink, x, 6.79, z + 3.194, 1.144, 0.43, 0.195)
            walls.box(nightlight, x, 6.79, z + 3.097, 1.096, 0.387, 0.023)
        for s in (-1, 1):
            for y in (7.08, 12.74, 19.84, 26.55, 33.925):
                walls.box(steel, s * 7.694, y, z + 3.21, 0.524, 1.156, 0.164)
                walls.box(nightlight, s * 7.694, y, z + 3.124, 0.477, 1.114, 0.021)
            walls.box(moss, s * 2.463, 2.741, z + 0.539, 0.088, 5.608, 1.074)
            walls.box(teak, s * 2.444, 2.741, z + 1.059, 0.11, 5.631, 0.057)
            walls.box(nightlight, s * 1.831, 2.413, z + 3.193, 0.34, 0.983, 0.21)
        for x in (-3.5, 0, 3.5):
            walls.box(nightlight, x, 33.961, z + 3.209, 1.071, 0.509, 0.163)
    for s in (-1, 1):
        frame.box(plinth, s * 9.908, 20.503, 0.135, 6.175, 24.967, 0.209)
        frame.box(lime, s * 9.91, 20.517, 14.35, 6.155, 24.963, 0.218)
        frame.box(lime, s * 7.101, 3.89, 14.35, 11.732, 8.187, 0.218)
        for i in range(3):
            x = s * (6.737 if i == 0 else 13.001)
            y = 8.169 if i < 2 else 32.82
            frame.rod(zinc, (x, y, 0.095), (x, y, 14.339), 0.059, 10)
            for level in range(4):
                frame.box(bronzed, x, y, 0.81 + 3.5 * level, 0.147, 0.161, 0.072)
    frame.box(plinth, 0, 36, 0.131, 25.967, 5.981, 0.204)
    frame.box(lime, 0, 36, 14.35, 25.97, 5.965, 0.218)
    frame.box(lime, 0, 3.011, 14.35, 5.11, 9.991, 0.218)
    frame.box(sage_moss, 0, -1.067, 0.441, 3.327, 1.441, 0.024)
    frame.box(sage_moss, 0, 6.969, 0.441, 3.079, 1.399, 0.024)
    frame.box(jamb, 0, 8.522, 0.224, 2.693, 1.137, 0.446)
    for j in range(3):
        h = 0.45 - 0.139 * j
        frame.box(shade, 0, 9.239 + j * 0.316, h * 0.5, 2.993, 0.323, h)
        frame.box(ash, 0, 9.372 + j * 0.316, h - 0.015, 3.01, 0.061, 0.038)
    repeat(frame, "Operable bays, glazing and cornices")
    repeat(walls, "Floor partitions, bedroom doors and numbered plaques")
    repeat(stairs, "Maple floors, switchbacks, rails and landings")
