"""Small fittings shared by the club rooms, rehearsal room and stages."""

from math import cos, sin, tau


def pedal(g, metal, x, mount, tip):
    """A tapered lever rolls into the oval toe plate. The socket hides its back."""
    y, z = mount
    dy, dz = tip[0] - y, tip[1] - z
    rings = []
    for t, width, thickness, lift in (
        (0, 0.013, 0.013, 0), (0.48, 0.012, 0.009, 0),
        (0.68, 0.022, 0.009, 0), (0.85, 0.024, 0.01, 0.005),
        (0.97, 0.018, 0.009, 0.012), (1, 0.009, 0.006, 0.015),
    ):
        rings.append([
            (x + width * cos(i * tau / 10), y + t * dy, z + t * dz + lift + thickness * sin(i * tau / 10))
            for i in range(10)
        ])
    g.add(
        metal, [point for ring in rings for point in ring],
        [(a, b, b + 10, a + 10) for a in range(50) for b in [a + 1 if a % 10 < 9 else a - 9]],
        True,
    )
    g.add(metal, rings[-1], [tuple(range(10))])


def ink_mark(g, ink, x, y, z, w, h):
    """Only the face of each printed stroke shows above the paper."""
    corners = [(x + u * w / 2, y, z + v * h / 2) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    g.add(ink, corners, [(0, 1, 2, 3)])


def grille(g, band, x, y, z, length, radius, height):
    """Bright wires across the windscreen. Keep its highest pole exposed."""
    for t in (-0.53, -0.28, 0, 0.28, 0.53):
        width = 0.045 if t else 0.093
        # Stop short of the crown used to position the performer.
        for side in (-1, 1):
            rings = []
            for u in (t - width / 2, t + width / 2):
                arc = []
                for i in range(-7, 8):
                    # Fold just the tips into the foam. The chord midway
                    # between samples must clear the underlying ellipsoid.
                    r = (0.89 if abs(i) == 7 else 1.014) * (1 - u * u) ** 0.5
                    angle = i * 0.221
                    arc.append((x + u * length, y + side * radius * cos(angle) * r, z + side * height * sin(angle) * r))
                rings.append(arc)
            g.add(band, rings[0] + rings[1], [(i, i + 1, i + 16, i + 15) for i in range(14)], True)
