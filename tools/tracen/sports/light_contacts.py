"""Walk contacts for the training floodlights, in mast-local coordinates."""

from math import hypot


def light_shell(mesh):
    """Retain the plinth, shaft, flanges and braces. Fit the tilted head once.

    The inaccessible bank is over 18 m high. Project it on its rake and
    normal so the shell also follows the visor and the backs of the fins.
    Keep the original winding and contact threshold below the cross member.
    """
    faces = []
    bank = []
    for p in mesh.polygons:
        points = [mesh.vertices[i].co[:] for i in p.vertices]
        if min(z for _, _, z in points) > 18.48:
            bank.extend(points)
        elif p.area >= 0.04:
            faces.append(points)
    length = hypot(0.29, 0.64)
    c, s = 0.64 / length, 0.29 / length
    projected = [(x, c * y - s * z, s * y + c * z) for x, y, z in bank]
    (left, right), (back, front), ends = [(min(v), max(v)) for v in zip(*projected)]
    corners = [
        (x, c * depth + s * h, c * h - s * depth)
        for h in ends
        for x, depth in ((left, back), (right, back), (right, front), (left, front))
    ]
    for face in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        faces.append([corners[i] for i in face])
    return faces
