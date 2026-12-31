"""Pressed steel louvers shared by the changing rooms and team pavilions."""


def louver(g, metal, shadow, x, y, z, width):
    """Seat the sloping hood against the door above a dark return."""
    def pair(radius, depth, height):
        return [(x + s * radius, y - depth, z + height) for s in (-1, 1)]

    r = width * 0.5
    g.add(shadow, pair(r, 0.0004, -0.007) + pair(r, 0.0004, 0.007), [(0, 1, 3, 2)])
    # Fold the two cheeks into the stamped opening. The front lip casts
    # a real shadow without a stack of protruding rectangular strips.
    g.add(
        metal,
        pair(r, 0, -0.004) + pair(r - 0.006, 0.013, -0.004)
        + pair(r - 0.006, 0.013, 0) + pair(r, 0, 0.009),
        [(2, 3, 5, 4), (4, 5, 7, 6), (0, 2, 4, 6), (1, 7, 5, 3)],
    )
