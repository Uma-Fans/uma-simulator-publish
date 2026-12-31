"""Fixed fittings for the vestibule, number plates and gallery lights."""

from math import pi

from craft import Mesh, bronze, gold, oak
from lodgings.site import (
    ash,
    bronzed,
    cedar,
    ink,
    join,
    nightlight,
    rice,
    steel,
    stories,
)


def plaque(detail, x, y, z, angle):
    # Bed the existing numbered plaque against the plaster. Its rear face
    # lies 22.5 mm off the wall. Keep the fittings off the door mesh.
    m = Mesh()
    m.slab(cedar, -1.1, -0.772, 0.071, 0.0935, 1.423, 1.599)
    for side in (-1, 1):
        u = -0.936 + side * 0.151
        m.rod(gold, (u, 0.18, 1.511), (u, 0.185, 1.511), 0.009, 8, 0.006, flat_caps=True)
    join(detail, m, x, y, z, angle)


def fixed_fittings(m):
    for level, z in enumerate(stories):
        for s in (-1, 1):
            if level:
                for i in (1, 2):
                    plaque(m, s * 5.2 * i, 5.53, z, 0)
            for i in range(5):
                plaque(m, s * 8.746, 10.5 + 5 * i, z, s * pi / 2)
        for i in (0, 2, 3, 4, 5):
            plaque(m, (i - 2.5) * 13 / 3, 34.88, z, pi)

    for s in (-1, 1):
        # Fixed jamb. Short bands straddle the pivot behind the open leaf.
        x = s * 1.064
        m.box(bronzed, x, -2.183, 0.603, 0.071, 0.012, 0.28)
        for h in (0.703, 1.73, 2.74):
            m.box(bronze, x, -2.184, h, 0.06, 0.014, 0.135)
            m.turn(gold, x, -2.197, [
                (h - 0.059, 0.008), (h - 0.054, 0.013), (h + 0.054, 0.013), (h + 0.059, 0.008),
            ], 10, flat_caps=True)
        # Bronze kick rail, hemmed edge and a shield over the lock.
        m.box(bronzed, s * 1.422, -2.218, 0.573, 0.705, 0.023, 0.19)
        m.box(bronze, s * 1.422, -2.23, 0.666, 0.713, 0.012, 0.015)
        m.rod(bronze, (x, -2.26, 1.351), (x, -2.276, 1.351), 0.043, 12, 0.033, flat_caps=True)
        m.box(ink, x, -2.276, 1.351, 0.005, 0.004, 0.025)


def light(m, x, y, z, *, long_axis=False):
    # Fold the long sides of the metal tray over the two lens edges.
    a = Mesh()
    if long_axis:
        w, d, h, top = 0.722, 0.339, 3.121, 3.289
    else:
        w, d, h, top = 1.34, 0.51, 3.1255, 3.2545
        a.slab(ink, -0.33 * w, 0.33 * w, -0.14, 0.14, top, 3.289)
    a.slab(steel, -w / 2, w / 2, -d / 2, d / 2, h + 0.043, top)
    a.slab(nightlight, -w / 2 + 0.022, w / 2 - 0.022, -d / 2 + 0.015, d / 2 - 0.015, h, h + 0.043)
    for s in (-1, 1):
        v = s * (d / 2 - 0.0075)
        a.box(steel, 0, v, h + 0.033, w, 0.015, 0.041)
        a.box(bronze, s * (w / 2 - 0.011), 0, h + 0.023, 0.022, d - 0.03, 0.054)
    join(m, a, x, y, z, pi / 2 if long_axis else 0)


def letterboxes(m):
    for s in (-1, 1):
        x = s * 5.364
        m.box(oak, x, 5.818, 1.28, 2.719, 0.247, 2.54)
        m.slab(ink, x - 1.326, x + 1.326, 5.72, 5.915, 0, 0.01)
        for i in range(6):
            u = x + (i - 2.5) * 0.439
            for j in range(6):
                z = 0.312 + 0.394 * j
                m.box(cedar, u, 5.958, z, 0.412, 0.067, 0.371)
                m.box(ink, u, 5.995, z + 0.072, 0.271, 0.021, 0.039)
                # Keep the paper inside the nickel frame, under the drip lip.
                m.box(steel, u, 5.997, z - 0.06, 0.154, 0.012, 0.047)
                m.box(rice, u, 6.006, z - 0.06, 0.131, 0.009, 0.036)
        m.box(ash, x, 5.819, 2.576, 2.791, 0.324, 0.074)


def mail_fittings(m):
    # Leave the locks and folded flap on the unbevelled gallery detail.
    for s in (-1, 1):
        for i in range(6):
            u = s * 5.364 + (i - 2.5) * 0.439
            for j in range(6):
                h = 0.762 + 0.394 * j
                m.box(bronze, u, 6.007, h + 0.091, 0.285, 0.021, 0.009)
                x = u + 0.128
                m.rod(bronze, (x, 5.9915, h - 0.06), (x, 6.006, h - 0.06), 0.022, 8, 0.017, flat_caps=True)
                m.box(ink, x, 6.006, h - 0.06, 0.004, 0.002, 0.019)
