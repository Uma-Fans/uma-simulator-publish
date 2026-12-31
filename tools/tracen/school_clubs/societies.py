"""Music practice, arts, print, textile and student services in the school wings."""

from math import pi

from craft import gold, iron, sage
from joinery import brass, chair, chrome
from school_clubs.lab import charts, lab, paper_set, speaker, terminal
from school_clubs.stage import drapes, mirror, music, velour
from school_clubs.wardrobe import easel, tailor
from teaching.atelier import (
    Detail,
    aqua,
    art,
    bright,
    cabinet,
    canvas,
    case,
    honey,
    pecan,
    planter,
    porcelain,
    seat,
    spruce,
    stool,
    task_lamp,
    trestle,
    zinc,
)

__all__ = [
    "archive",
    "drapes",
    "easel",
    "gallery",
    "lab",
    "lounge",
    "music",
    "office",
    "paper_set",
    "speaker",
    "tailor",
    "terminal",
    "velour",
    "wash",
]


def gallery(r):
    for j in range(4):
        r.place(
            "Studio   /   framed print",
            lambda j=j: art(j, 1.255, 1.686),
            (j - 1.5) * 1.669,
            4.989,
            2.009,
            key=("art", j),
        )
    for i in range(4):
        x = -1.533 if i % 2 == 0 else 1.469
        y = -1.84 + 3.396 * (i // 2)
        r.place(
            "Easel and paint pans",
            lambda i=i: easel(i),
            x,
            y,
            0.011,
            0.208 * x,
            key=("easel", i),
        )
        r.place("Studio stool", stool, x + 0.181 * x, y - 0.917, 0.009, key="seat")
    r.place(
        "Drawing supplies",
        lambda: cabinet(2.931, 0.671, 0.966, honey, 6, True),
        0.09,
        4.455,
        0.009,
    )
    for i in range(4):
        r.place(
            "Paper and brushes",
            lambda i=i: paper_set(i),
            -1.141 + i * 0.738,
            4.467,
            0.98,
            0.051 * i,
            key=("papers", i),
        )


def archive(r):
    for j in range(3):
        for s in (-1, 1):
            for a in (0, pi):
                r.place(
                    "Bound periodicals",
                    lambda j=j: case(1.771, 2.318, 6, "archive", j),
                    s * 1.169,
                    -2.232 + j * 2.419 + (0.233 if a else -0.233),
                    0.009,
                    a,
                    key=("period", j),
                )
    for j in range(4):
        r.place(
            "Map drawers",
            lambda: cabinet(1.373, 0.793, 1.38, honey, 2, True),
            1.427 * j - 2.137,
            4.651,
            0.011,
            key="map-file",
        )


def lounge_settee(fabric):
    # Keep the seat marks, cushion heights and full backs. Shorten the
    # projecting apron, piping, arm caps and front feet together.
    g = seat(2.49, fabric)
    g.transform(0, lambda x, y, z: (x, y * 0.637 if y < 0 else y, z))
    return g


def salon_table():
    # Keep the paper and pencil pot on the original centreline. Flat
    # glides bridge the sloping cut at the ends of the four splayed legs.
    g = trestle(1.566, 0.414, 0.476, foot_z=0.015)
    for x in (-0.667, 0.667):
        for y in (-0.145, 0.145):
            g.turn(iron, x, y, [(0, 0.038), (0.014, 0.039), (0.022, 0.036)], 10, flat_caps=True)
    return g


def lounge(r, j):
    # The continuous path between the two gallery doors is kept clear at ground level.
    for i in [-1, 1]:
        y = i * (4.94 if j == 0 else 3.331)
        r.place(
            "Settee   /   chenille",
            lambda: lounge_settee((canvas, velour, spruce)[j]),
            -0.394,
            y,
            0.009,
            0 if i > 0 else pi,
            key=("lounge", j),
        )
        r.place(
            "Salon table",
            salon_table,
            -0.386,
            y - i * (1.351 if j == 0 else 1.048),
            0.009,
            key="low",
        )
        r.place(
            "School paper",
            lambda: paper_set(3),
            -0.383,
            y - i * (1.34 if j == 0 else 1.037),
            0.486,
            -i * 0.09,
            key=("papers", 3),
        )
        r.place("Garden view", planter, 2.842, 4.43 * i, 0.006, key="fern")
        r.place(
            "Club photograph",
            lambda: art(j, 1.255, 1.686),
            -0.378,
            i * 5.695,
            2.167,
            0 if i > 0 else pi,
            key=("art", j),
        )
        r.place(
            "Back issues",
            lambda: case(1.459, 2.118, 5, "books", j),
            -2.43,
            i * 5.419,
            0.012,
            0 if i > 0 else pi,
            key=("journals", j),
        )
    if j:
        r.place(
            "Foyer   /   announcements",
            charts,
            -3.711,
            0.41,
            1.931,
            pi / 2,
            key="calendar",
        )
        r.place(
            "Screened seating",
            lambda: lounge_settee(canvas),
            2.443,
            0,
            0.009,
            -pi / 2,
            key=("lounge", 0),
        )


def office(r, n):
    for i in range(4):
        r.place(
            "Registers",
            lambda i=i: case(1.587, 2.319, 6, "files" if i % 2 else "books", i),
            (i - 1.5) * 1.69,
            4.762,
            0.012,
            key=("register", i),
        )
    for i in [0, 1]:
        x = -1.523 + i * 3.075
        y = 1.566 if n == 0 else 0.273
        r.place(
            "Administration   /   writing desk", trestle, x, y, 0.009, key="trestle"
        )
        r.place(
            "Administration   /   chair",
            chair,
            x,
            y + 0.766,
            0.009,
            -pi / 2,
            key="recital",
        )
        r.place(
            "Staff desk accessories",
            lambda i=i: paper_set(i),
            x + 0.592,
            y,
            0.7771,
            0.037 * i + pi,
            key=("papers", i),
        )
        r.place(
            "Visitor records",
            lambda: terminal(3),
            x - 0.21,
            y,
            0.7771,
            pi,
            key=("terminal", 3),
        )
        r.place(
            "Desk lamp",
            task_lamp,
            x - 0.779,
            y - 0.232,
            0.7771,
            pi / 2,
            key="desk-light",
        )
    if n == 0:
        r.place(
            "Welcome counter",
            lambda: cabinet(4.137, 0.765, 1.091, honey, 7),
            0,
            -0.351,
            0.009,
        )
        g = Detail()
        g.face(spruce, 0, 0, 0.152, 1.479, 0.284, 0.058)
        g.sign(gold, "学 生 課", 0, -0.035, 0.148, 0.813, 0.152)
        for x in [-0.517, 0.517]:
            g.box(pecan, x, 0, 0.019, 0.106, 0.234, 0.038)
        g.turn(
            brass,
            0.986,
            0,
            [
                (0, 0.093),
                (0.026, 0.092),
                (0.076, 0.069),
                (0.096, 0.017),
                (0.118, 0.019),
            ],
        )
        r.place("Student services bell and sign", g, 0.021, -0.465, 1.102)
    else:
        r.place("Conference table", trestle, 0, -2.148, 0.009, key="trestle")
        for side in [-1, 1]:
            r.place(
                "Interview seat",
                chair,
                1.272 * side,
                -2.148,
                0.009,
                pi if side > 0 else 0,
                key="recital",
            )
    r.place(
        "Lobby seating",
        lambda: seat(2.493, canvas),
        0,
        -4.582,
        0.009,
        pi,
        key="visitor",
    )
    for s in [-1, 1]:
        r.place("Lobby plant", planter, s * 2.914, -4.332, 0.009, key="fern")


def wash(r):
    # Recessed cubicles across the rear. The entry opens onto a clear shared aisle.
    for i in range(3):
        x = (i - 1) * 1.606 + 0.386
        g = Detail()
        for s in [-1, 1]:
            g.box(sage, s * 0.777, 0, 1.214, 0.046, 1.616, 2.113)
            g.box(zinc, s * 0.763, -0.791, 1.168, 0.041, 0.074, 2.241)
            g.box(spruce, s * 0.733, -0.793, 1.134, 0.048, 0.081, 2.226)
        g.box(sage, 0, -0.796, 1.204, 1.409, 0.046, 2.071)
        g.box(brass, 0.531, -0.829, 1.275, 0.086, 0.016, 0.066)
        g.rod(chrome, (0.528, -0.905, 0.937), (0.528, -0.905, 1.174), 0.014)
        for z in [0.95, 1.16]:
            g.rod(chrome, (0.528, -0.811, z), (0.528, -0.905, z), 0.013)
        g.rounded(porcelain, 0, 0.543, 0.572, 0.469, 0.262, 0.756, 0.052, 0.018)
        g.ell(porcelain, 0, 0.201, 0.299, 0.201, 0.311, 0.173, 12)
        g.rounded(porcelain, 0, 0.226, 0.207, 0.267, 0.51, 0.407, 0.089, 0.014)
        g.rounded(porcelain, 0, 0.208, 0.459, 0.419, 0.612, 0.046, 0.179, 0.014)
        g.rod(chrome, (0, 0.529, 0.942), (0, 0.529, 0.956), 0.034)
        r.place("Wash suite   /   screened stall", g, x, 1.595, 0.016, key="stall")
    g = Detail()
    g.rounded(canvas, 0, 0, 0.742, 4.648, 0.632, 0.334, 0.031, 0.009)
    g.rounded(porcelain, 0, 0, 0.909, 4.733, 0.686, 0.051, 0.027, 0.007)
    for i in range(4):
        x = (i - 1.5) * 1.133
        g.rounded(iron, x, 0.013, 0.939, 0.714, 0.447, 0.009, 0.108, 0.002)
        g.rounded(sage, x, 0.013, 0.945, 0.677, 0.412, 0.008, 0.098, 0.003)
        g.rounded(porcelain, x, 0.013, 0.948, 0.586, 0.351, 0.008, 0.097, 0.003)
        g.turn(chrome, x, 0.019, [(0.953, 0.029), (0.958, 0.028)])
        g.pipe(
            chrome,
            [
                (x, 0.271, 0.929),
                (x, 0.271, 1.166),
                (x, 0.239, 1.199),
                (x, 0.107, 1.199),
                (x, 0.09, 1.164),
            ],
            0.021,
        )
        g.face(zinc, x, 0.277, 1.794, 1.041, 1.323, 0.039, 0.046)
        g.face(mirror, x, 0.242, 1.795, 0.992, 1.264, 0.021, 0.043)
        g.box(bright, x, 0.237, 2.517, 1.004, 0.093, 0.063)
        g.turn(
            aqua,
            x + 0.415,
            0.158,
            [(0.94, 0.044), (1.071, 0.049), (1.089, 0.021), (1.114, 0.014)],
        )
        g.box(iron, x + 0.438, 0.158, 1.128, 0.078, 0.014, 0.014)
    r.place("Mirrors and four washbasins", g, 0.337, -2.137, 0.01, pi, key="wash")
    r.place(
        "Service towels",
        lambda: cabinet(1.433, 0.514, 1.023, porcelain, 2),
        3.438,
        -0.018,
        0.009,
        -pi / 2,
        key="towels",
    )
