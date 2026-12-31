"""From the colonnade to the north court, lecture theatre and upstairs exhibition."""

from math import cos, pi, sin

from craft import collection, glazing, iron, ivory, lime, paving
from joinery import brass, chair, chrome, ink, paper
from school_clubs.music import grille
from school_clubs.societies import drapes, easel, paper_set, speaker, velour
from student_rooms.student_services import cake
from teaching.atelier import (
    Detail,
    Site,
    aqua,
    art,
    birch,
    biscuit,
    bright,
    cabinet,
    case,
    ceiling,
    close,
    graphite,
    honey,
    mint,
    navy,
    pecan,
    planter,
    porcelain,
    rose,
    seat,
    spruce,
    stool,
    task_lamp,
    terracotta,
    trestle,
    vellum,
    zinc,
)
from teaching.rooms import woven_floor
from teaching.school import floor, step

wing = globals()["sources"]["districts"]["wings"]
north = collection("North court   /   public programmes", wing)
DISTRICT_VIEWS = []


def add(room, *spec):
    DISTRICT_VIEWS.append(room.view(*spec))


def rail(g, x, y, u, v, h, *, ends=True):
    n = round(((u - x) ** 2 + (v - y) ** 2) ** 0.5 / 0.169)
    g.rod(pecan, (x, y, h + 1.105), (u, v, h + 1.105), 0.046)
    g.rod(brass, (x, y, h + 0.098), (u, v, h + 0.098), 0.023)
    for j in range(n + 1) if ends else range(1, n):
        dx, dy = x + (u - x) * j / n, y + (v - y) * j / n
        g.rod(
            pecan if j in [0, n] else iron,
            (dx, dy, h),
            (dx, dy, h + 1.105),
            0.042 if j in [0, n] else 0.015,
        )


def stair():
    g = Detail()
    rise = step / 26
    rail_height = 0.928
    for f in [0, 1]:
        x = 0.841 * (2 * f - 1)
        y0 = -1.78 if not f else 1.405
        y1 = 1.405 if not f else -1.78
        for i in range(13):
            y = y0 + (y1 - y0) * (i + 0.5) / 13
            z = rise * (i + 1 + f * 13)
            g.box(pecan, x, y, z - 0.129, 1.553, 0.251, 0.257)
            g.box(honey, x, y, z - 0.024, 1.571, 0.272, 0.048)
            g.box(
                brass, x, y + (0.104 if f else -0.104), z - 0.002, 1.565, 0.022, 0.006
            )
            for s in [-1, 1]:
                v = x + s * 0.746
                g.rod(iron, (v, y, z), (v, y, z + rail_height), 0.021)
                g.turn(
                    brass,
                    v,
                    y,
                    [(z, 0.037), (z + 0.019, 0.035), (z + 0.030, 0.022)],
                    8,
                )
        for s in [-1, 1]:
            v = x + s * 0.746
            # A post stands at mid-tread, half a rise above the pitch line.
            for dz, m, thick in [
                (rail_height + rise / 2, honey, 0.05),
                (-0.13, pecan, 0.085),
                (0.721 + rise / 2, brass, 0.018),
            ]:
                g.rod(
                    m, (v, y0, dz + 2.275 * f), (v, y1, dz + 2.275 * (1 + f)), thick, 12
                )
    g.box(pecan, 0, 2.005, 2.166, 3.348, 1.23, 0.218)
    g.box(honey, 0, 2.01, 2.26, 3.347, 1.224, 0.03)
    # Terminate the raking rails against the landing posts. Adjacent runs
    # share their corner posts so the wood does not flicker at the joint.
    for x in [-1.587, 1.587]:
        rail(g, x, 1.405, x, 2.509, 2.275)
    rail(g, -1.587, 2.509, 1.587, 2.509, 2.275, ends=False)
    rail(g, -1.844, -1.804, -1.844, 2.656, step, ends=False)
    rail(g, -1.844, -1.804, 0.095, -1.804, step)
    rail(g, -1.844, 2.656, 1.694, 2.656, step)
    return g


def floorrooms(name, x, y, w, d):
    lower = Site(north, name + "   /   lower", (x, y, floor))
    upper = Site(north, name + "   /   upper", (x, y, floor + step))
    lower.place(
        "Two flights   /   brass nosings", stair, w / 2 - 2.017, key="twin-flight"
    )
    a, b, c = w / 2 - 0.345, d / 2 - 0.377, w / 2 - 3.845
    for i, r in enumerate([lower, upper]):
        g = Detail()
        woven_floor(g, -a, c, -b, b, 0.009)
        stair_sides = [(-b, -1.78), (2.63, b)]
        for bottom, top in stair_sides if i else [(-b, b)]:
            if top > bottom:
                woven_floor(g, c, a, bottom, top, 0.009)
        for s in [-1, 1]:
            # The lower cornice stops at the east stairwell, clear of the return rail.
            for bottom, top in stair_sides if not i and s == 1 else [(-b, b)]:
                if top > bottom:
                    mid = (bottom + top) / 2
                    g.box(honey, a * s, mid, 3.881, 0.226, top - bottom, 0.156)
                    g.box(lime, a * s, mid, 4.036, 0.353, top - bottom, 0.136)
            g.box(honey, 0, b * s, 3.881, 2 * a, 0.226, 0.156)
            g.box(lime, 0, b * s, 4.036, 2 * a, 0.363, 0.136)
        for j in range(int(w / 6) - 1):
            xx = -w / 2 + 6 * (j + 1)
            g.box(pecan, xx, 0, 4.017, 0.301, 2 * b, 0.274)
            for s in [-1, 1]:
                g.box(honey, xx, s * (b - 0.29), 3.826, 0.36, 0.641, 0.149)
                g.rod(pecan, (xx, s * b, 3.497), (xx, s * (b - 0.645), 3.93), 0.056)
        r.place("Parquet and cornice", g, key=("theatre", w, i))
        for xx in range(int(w / 3)):
            X = (xx + 0.5) * 3 - w / 2
            for yy in [-3.73, 0, 3.73] if d > 6 else [-1.186, 1.343]:
                if not i and d > 6 and xx in (0, 6):
                    # Leave the curtain track and transverse acoustic partition clear.
                    continue
                if not i and X > c and abs(yy) < 3:
                    continue
                # Raise the shared crown to the underside of the deck or roof.
                lift = (4.38 if i else 4.31) - 4.131
                r.place("Reading light", ceiling, X, yy, lift, key="study-pendant")
                r.light(X, yy, 3.275 + lift, 131, 2.476)
    return lower, upper


def theatre_seat():
    # A compact tip-up pan and a thin veneered back share the 945 mm pitch.
    # Keep the full 510 mm walking capsule clear even beside a pair of arms.
    g = Detail()
    for s in [-1, 1]:
        g.rounded(iron, 0.281 * s, 0.023, 0.029, 0.085, 0.374, 0.062)
        g.box(iron, 0.281 * s, 0.035, 0.276, 0.062, 0.219, 0.435)
        g.rounded(pecan, 0.281 * s, 0.03, 0.512, 0.072, 0.356, 0.161)
        g.rounded(honey, 0.281 * s, 0.025, 0.604, 0.084, 0.376, 0.047, 0.039, 0.01)
        # Flush pivot and a smaller brass pin on the inner face.
        g.rod(iron, (0.248 * s, 0.091, 0.413), (0.238 * s, 0.091, 0.413), 0.032, 10)
        g.rod(brass, (0.248 * s, 0.091, 0.413), (0.251 * s, 0.091, 0.413), 0.015, 8)
    g.rounded(velour, 0, 0.018, 0.428, 0.481, 0.366, 0.131, 0.049, 0.036)
    k = len(g.v)
    g.face(honey, 0, 0.031, 0, 0.551, 0.696, 0.038, 0.073)
    g.face(velour, 0, -0.025, 0, 0.529, 0.669, 0.076, 0.068)
    g.transform(k, lambda x, y, z: (x, y + 0.156 + 0.085 * z, 0.698 + z))
    for s in [-1, 1]:
        g.ell(brass, s * 0.225, 0.225, 0.923, 0.011, 0.007, 0.011, 7)
    return g


def stage_screen():
    g = Detail()
    g.face(pecan, 0, 0, 2.354, 6.72, 3.121, 0.131)
    g.face(paper, 0, -0.072, 2.353, 6.56, 2.931, 0.024)
    g.box(spruce, 0, -0.091, 3.398, 6.539, 0.014, 0.645)
    g.sign(ivory, "トレセン学園  公開講座", 0, -0.103, 3.43, 4.366, 0.334)
    g.sign(ink, "RHYTHM    /    STRIDE    /    PACE", 0, -0.103, 2.773, 3.266, 0.143)
    for j in range(5):
        g.box(zinc, 0, -0.092, 1.214 + 0.297 * j, 5.273, 0.006, 0.008)
    for i, m in enumerate([aqua, rose]):
        pts = [
            (
                -2.57 + j * 0.064,
                -0.109 - 0.016 * i,
                1.343
                + 0.008 * j
                + 0.232 * i
                + 0.108 * sin(j * 0.178 + i)
                + 0.127 * sin(0.49 * j),
            )
            for j in range(81)
        ]
        g.pipe(m, pts, 0.018, 7)
        for x, y, z in pts[::8]:
            g.rod(m, (x, y, z), (x, y - 0.026, z), 0.037, 12)
    return g


def theatre(r):
    g = Detail()
    g.rounded(pecan, -10.746, 0, 0.162, 5.58, 9.952, 0.31, 0.144, 0.015)
    g.rounded(honey, -10.746, 0, 0.327, 5.642, 10.003, 0.055, 0.166, 0.012)
    g.rounded(honey, -7.743, 0, 0.09, 0.469, 3.051, 0.173, 0.052, 0.01)
    # Inlaid brass and grip strips stop before the rounded ends.
    for x, top in ((-7.5085, 0.1765), (-7.925, 0.3545)):
        for inset, m in ((0.029, brass), (0.058, graphite), (0.081, graphite)):
            g.rounded(m, x - inset, 0, top, 0.012, 2.885, 0.003, 0.005, 0.001, 1)
    for a, b in [(-5.72, -4.8), (-3.18, 3.18), (4.8, 5.72)]:
        g.box(lime, 4.812, (a + b) / 2, 2.156, 0.162, b - a, 4.29)
        for x in [4.702, 4.921]:
            g.box(pecan, x, (a + b) / 2, 0.122, 0.074, b - a, 0.244)
            for j in range(round((b - a) * 3)):
                g.box(honey, x, a + 0.169 + j * 0.33, 2.07, 0.051, 0.156, 3.826)
    g.box(pecan, 4.814, 0, 3.706, 0.238, 11.31, 1.229)
    r.place("Praxis   /   stage and sound baffles", g)
    for j in range(10):
        for s in [-1, 1]:
            for i in range(5):
                r.place(
                    "Raked back   /   tip-up seat",
                    theatre_seat,
                    (-6.932 + j * 0.945 if j < 7 else 1.423 + (j - 7) * 0.945),
                    s * (0.932 + i * 0.66),
                    0.011,
                    -pi / 2,
                    key="folding-velour",
                )
    r.place("Stage velour", drapes, -13.47, 0, 0.355, pi / 2, key="velour")
    r.place(
        "Projection   /   pacing",
        stage_screen,
        -13.139,
        0,
        0.257,
        pi / 2,
        key="screen-stride",
    )
    for s in [-1, 1]:
        r.place(
            "Full range monitor",
            speaker,
            -12.44,
            s * 3.787,
            0.358,
            pi / 2,
            key="north-speaker",
        ).scale = (2, 2, 2)
        r.place("Ficus", planter, -9.078, s * 4.208, 0.356, key="fern")
        r.light(-10.85, s * 2.398, 3.67, 171, 1.211)
    g = Detail()
    g.rounded(pecan, 0, 0, 0.071, 0.674, 0.841, 0.132, 0.028)
    g.rounded(honey, 0, 0.046, 0.598, 0.417, 0.594, 0.939)
    g.rounded(pecan, 0, 0, 1.127, 0.628, 0.811, 0.127, 0.053)
    # Preserve the top face used for palm placement. Roll the edge in a
    # separate walnut moulding below it, with a low stop beside the notes.
    g.rounded(honey, 0, 0, 1.084, 0.634, 0.817, 0.022, 0.056, 0.009, 3)
    g.rounded(brass, 0, 0, 1.096, 0.631, 0.814, 0.006, 0.056, 0.002, 2)
    g.rounded(honey, 0, -0.222, 1.202, 0.467, 0.041, 0.024, 0.014, 0.006, 2)
    g.rod(brass, (-0.21, -0.22, 1.214), (0.21, -0.22, 1.214), 0.004, 8)
    g.turn(iron, 0.176, 0.247, [(1.19, 0.051), (1.198, 0.051), (1.211, 0.032), (1.215, 0.019)], 18, flat_caps=True)
    g.turn(brass, 0.176, 0.247, [(1.214, 0.018), (1.228, 0.018), (1.23, 0.012)], 16, flat_caps=True)
    g.pipe(
        iron,
        [(0.176, 0.247, 1.222), (0.176, 0.247, 1.36), (0.17, 0.246, 1.39),
         (0.15, 0.244, 1.414), (0.027, 0.226, 1.507), (-0.028, 0.221, 1.552)],
        0.011,
        8,
    )
    g.rod(brass, (0.002, 0.221, 1.558), (-0.041, 0.221, 1.558), 0.014, 12, 0.021, flat_caps=True)
    g.ell(graphite, -0.075, 0.221, 1.558, 0.065, 0.024, 0.024)
    grille(g, iron, -0.075, 0.221, 1.558, 0.065, 0.024, 0.024)
    g.sign(brass, "TRACEN", 0.0, -0.256, 0.72, 0.335, 0.073)
    r.place("Lectern   /   microphone", g, -9.338, -2.276, 0.354, pi / 2)
    # Only the score sits on the lectern. A full pen tray overhangs its edge.
    notes = Detail()
    notes.box(paper, 0, 0, 0.002, 0.22, 0.303, 0.004)
    for j in range(12):
        notes.box(
            iron,
            -0.006,
            0.099 - j * 0.016,
            0.0042,
            0.144 - 0.012 * (j % 3),
            0.0014,
            0.0003,
        )
    r.place("Lecture notes", notes, -9.327, -2.309, 1.5446, pi / 2)
    for y in [-1.433, 1.429]:
        r.place(
            "Foyer   /   resting couch",
            lambda: seat(2.485, spruce, foot_z=-0.003),
            5.454,
            y,
            0.012,
            pi / 2,
            key="bench-landing",
        )
    for i in range(4):
        r.place(
            "Cloakroom lockers",
            lambda: cabinet(1.743, 0.616, 1.734, birch, 4, foot_z=-0.003),
            7.752 + i * 1.806,
            5.142,
            0.012,
            key="cloakroom-lockers",
        )
    r.place(
        "Programmes   /   sideboard",
        lambda: cabinet(2.612, 0.64, 0.914),
        8.433,
        0.944,
        0.012,
        key="programme-desk",
    )
    r.place(
        "Floor schedule", lambda: paper_set(4), 7.826, 0.838, 0.928, key=("papers", 4)
    )
    r.place("Reception lamp", task_lamp, 8.991, 1, 0.929, key="desk-light")
    r.place("House plant", planter, 10.422, 0.824, 0.014, key="fern")
    r.place("Desk chair", chair, 8.471, 1.869, 0.009, -pi / 2, key="recital")
    add(
        r,
        "assembly",
        "North lecture theatre",
        (4.183, -0.284, 1.751),
        (-10.394, 0.633, 1.311),
        23,
    )


def miniature():
    g = Detail()
    g.rounded(pecan, 0, 0, 0.127, 4.012, 3.209, 0.214, 0.148)
    g.rounded(honey, 0, 0, 0.535, 3.89, 3.011, 0.829, 0.081)
    for i in range(46):
        for s in [-1, 1]:
            g.box(pecan, (i - 22.5) * 0.081, s * 1.51, 0.55, 0.039, 0.023, 0.628)
    g.rounded(pecan, 0, 0, 0.984, 4.181, 3.351, 0.129, 0.105)
    g.rounded(brass, 0, 0, 1.04, 4.191, 3.361, 0.017, 0.113)
    g.rounded(mint, 0, 0, 1.066, 4.039, 3.227, 0.037, 0.089)

    def block(x, y, w, d, h):
        z = 1.085
        g.box(terracotta, x, y, z + h / 2, w, d, h)
        g.box(navy, x, y, z + h + 0.008, w + 0.013, d + 0.013, 0.022)
        for i in range(round(w / 0.092)):
            for j in range(3):
                g.box(
                    vellum,
                    x - w / 2 + 0.047 + i * 0.092,
                    y - d / 2,
                    z + h * (0.2 + 0.31 * j),
                    0.053,
                    0.005,
                    h * 0.197,
                )
        for s in [-1, 1]:
            g.box(
                ivory,
                x + w * s * 0.469,
                y - d / 2,
                z + 0.501 * h,
                0.022,
                0.025,
                h + 0.009,
            )

    g.box(vellum, 0, -0.717, 1.085, 0.269, 1.759, 0.006)
    g.turn(vellum, 0, -0.158, [(1.086, 0.366), (1.092, 0.366)], 40)
    for i in range(33):
        t = pi * i / 32
        g.box(ivory, 0.572 * cos(t), -0.056 - 0.572 * sin(t), 1.16, 0.027, 0.031, 0.15)
    g.pipe(
        navy,
        [
            (0.572 * cos(pi * i / 32), -0.056 - 0.572 * sin(pi * i / 32), 1.246)
            for i in range(33)
        ],
        0.033,
        8,
    )
    g.turn(
        brass,
        0,
        -0.158,
        [(1.092, 0.106), (1.118, 0.106), (1.152, 0.046), (1.25, 0.012)],
        24,
    )
    for s in [-1, 1]:
        block(0.851 * s, 0.144, 0.218, 1.058, 0.343)
        block(0.851 * s, -0.867, 0.218, 0.719, 0.151)
        for j in range(8):
            g.ell(spruce, 0.24 * s, -0.749 - j * 0.111, 1.142, 0.036, 0.039, 0.075, 7)
        for j in range(7):
            block(
                s * (1.218 + 0.381 * (j % 2)),
                -1.297 + (j // 2) * 0.666,
                0.29,
                0.546,
                0.076 + 0.014 * j,
            )
    block(0, 0.466, 1.328, 0.397, 0.324)
    block(0, 0.266, 0.271, 0.281, 0.627)
    g.rod(ivory, (0, 0.107, 1.586), (0, 0.124, 1.586), 0.087, 24)
    g.rod(pecan, (0, 0.105, 1.586), (0.027, 0.105, 1.636), 0.008)
    g.rod(pecan, (0, 0.105, 1.586), (-0.046, 0.105, 1.586), 0.006)
    g.box(navy, 0, 1.109, 1.108, 1.786, 0.174, 0.064)
    for j in range(5):
        r = 0.253 + j * 0.042
        q = [
            (
                0.653 * s + r * cos((i / 30 - (0.5 if s == 1 else 1.5)) * pi),
                1.103 + r * sin((i / 30 - (0.5 if s == 1 else 1.5)) * pi),
                1.096,
            )
            for s in [1, -1]
            for i in range(31)
        ]
        g.pipe(terracotta if j % 2 == 0 else paper, q + [q[0]], 0.018, 6)
    g.sign(brass, "トレセン学園", 0, -1.525, 0.564, 1.265, 0.128)
    return g


museum_glass = glazing("Exhibition • low iron glass", "afaec3", 0.963)


def medals(n):
    g = cabinet(2.282, 0.945, 0.91, honey, 4)
    for s in [-1, 1]:
        for v in [-1, 1]:
            g.rod(
                brass,
                (1.087 * s, 0.416 * v, 0.913),
                (1.087 * s, 0.416 * v, 1.947),
                0.014,
                8,
            )
        g.box(museum_glass, 1.099 * s, 0, 1.43, 0.006, 0.857, 1.026)
        g.box(museum_glass, 0, s * 0.432, 1.43, 2.198, 0.009, 1.026)
    g.box(honey, 0, 0, 1.98, 2.263, 0.946, 0.076)
    g.box(bright, 0, 0, 1.937, 1.907, 0.384, 0.012)
    g.box(velour, 0, 0, 0.933, 2.131, 0.79, 0.046)
    for i in [-1, 0, 1]:
        x = i * 0.658
        m = (zinc, brass, terracotta)[(n + i) % 3]
        g.rounded(pecan, x, 0, 1.053, 0.45, 0.372, 0.184, 0.024, 0.008)
        g.box(brass, x, -0.191, 1.041, 0.293, 0.009, 0.088)
        g.sign(ink, str(1987 + n * 4 + i), x, -0.197, 1.041, 0.126, 0.041)
        g.turn(
            m,
            x,
            0,
            [
                (1.14, 0.139),
                (1.179, 0.137),
                (1.2, 0.076),
                (1.293, 0.035),
                (1.353, 0.068),
                (1.39, 0.05),
                (1.44, 0.126),
                (1.522, 0.168),
                (1.696, 0.177),
                (1.716, 0.192),
                (1.735, 0.164),
                (1.531, 0.146),
                (1.434, 0.058),
            ],
            28,
        )
        for s in [-1, 1]:
            g.pipe(
                m,
                [
                    (
                        x + s * (0.117 + 0.135 * sin(pi * j / 16)),
                        0,
                        1.47 + 0.196 * j / 16 + 0.051 * sin((j - 8) * pi / 12),
                    )
                    for j in range(17)
                ],
                0.016,
                7,
            )
    return g


def museum(r):
    r.place("Campus   /   architectural maquette", miniature, -3.742, 0, 0.011)
    for n in range(4):
        for s in [-1, 1]:
            r.place(
                "Honours   /   cup case",
                lambda n=n: medals(n),
                -11.321 + 5.112 * n,
                s * 4.064,
                0.011,
                pi if s < 0 else 0,
                key=("medals", n),
            )
    for s in [-1, 1]:
        for j in [0, 1]:
            x = -9.041 + j * 10.816
            r.place(
                "Listening bench",
                lambda: seat(2.485, spruce, foot_z=-0.003),
                x,
                s * 1.099,
                0.012,
                0 if s < 0 else pi,
                key="bench-landing",
            )
        r.place("House plant", planter, -13.836, s * 4.769, 0.011, key="fern")
        r.place("House plant", planter, 6.688, s * 4.769, 0.011, key="fern")
    for i in range(4):
        r.place(
            "Rare volumes",
            lambda i=i: case(2.017, 2.313, 6, "books", i),
            8.442,
            i * 2.234 - 2.672,
            0.015,
            -pi / 2,
            key=("maquette", i),
        )
    for i in range(3):
        r.place(
            "Founders   /   study",
            lambda i=i: art(10 + i, 2.01, 2.43),
            -13.574,
            2.931 * (i - 1),
            1.788,
            pi / 2,
            key=("founder", i),
        )
    add(
        r,
        "miniature",
        "The academy in miniature",
        (-2.46, -4.24, 2.974),
        (-3.872, -0.184, 1.329),
        33,
    )
    add(
        r,
        "cups",
        "The honours gallery",
        (-13.285, -1.954, 1.435),
        (-7.248, -3.125, 1.417),
        27,
    )


def coffee():
    g = Detail()
    g.turn(
        biscuit, 0, 0, [(0, 0.067), (0.009, 0.093), (0.019, 0.089), (0.011, 0.05)], 24
    )
    g.turn(
        porcelain,
        0,
        0,
        [(0.01, 0.031), (0.024, 0.042), (0.079, 0.05), (0.08, 0.045), (0.062, 0.043)],
        28,
    )
    g.turn(pecan, 0, 0, [(0.065, 0.046), (0.071, 0.046)], 28)
    g.pipe(
        biscuit,
        [
            (
                0.045 + 0.029 * cos(j * pi / 14 - pi / 2),
                0,
                0.05 + 0.023 * sin(j * pi / 14 - pi / 2),
            )
            for j in range(15)
        ],
        0.005,
        6,
    )
    for j in range(4):
        g.ell(vellum, 0, 0.019 - 0.01 * j, 0.071, 0.013 + 0.003 * j, 0.004, 0.0009, 8)
    return g


def barista():
    g = Detail()
    g.rounded(zinc, 0, 0, 0.053, 1.061, 0.562, 0.106, 0.043)
    g.rounded(pecan, 0, 0.181, 0.328, 1.058, 0.202, 0.519, 0.027)
    g.rounded(spruce, 0, 0, 0.501, 1.091, 0.562, 0.22, 0.054)
    g.face(brass, 0, -0.292, 0.491, 0.285, 0.121, 0.018, 0.012)
    g.sign(ink, "CAFFE", 0, -0.303, 0.493, 0.208, 0.056)
    for i in range(42):
        g.box(graphite, (i - 20.5) * 0.024, -0.098, 0.109, 0.012, 0.322, 0.008)
    for s in [-1, 1]:
        x = s * 0.297
        g.turn(
            chrome,
            x,
            -0.105,
            [(0.311, 0.022), (0.34, 0.068), (0.358, 0.077), (0.414, 0.077)],
        )
        g.rod(pecan, (x, -0.106, 0.351), (x, -0.311, 0.343), 0.02)
        for i in range(4):
            g.rod(
                paper,
                (x + 0.055 * (i - 1.5), -0.278, 0.483),
                (x + 0.055 * (i - 1.5), -0.301, 0.483),
                0.016,
                10,
            )
        for j in range(3):
            g.turn(
                biscuit, x - 0.116 + j * 0.115, 0, [(0.611, 0.052), (0.691, 0.039)], 16
            )
        g.pipe(
            zinc,
            [
                (x * 1.54, -0.166, 0.426),
                (x * 1.59, -0.182, 0.296),
                (x * 1.326, -0.22, 0.194),
            ],
            0.008,
            7,
        )
    return g


def cafe(r):
    r.place(
        "Counter   /   north tea room",
        lambda: cabinet(4.554, 0.828, 1.087, honey, 7),
        -0.74,
        0.373,
        0.01,
    )
    r.place(
        "Back bar", lambda: cabinet(4.577, 0.57, 0.849, pecan, 6), -0.771, 2.344, 0.011
    )
    r.place("Espresso machine", barista, 0.444, 2.276, 0.868)
    r.place("Pastry of the day", cake, -1.643, 0.297, 1.102, key="teashop-cake")
    g = Detail()
    g.rounded(graphite, 0, 0, 0.053, 0.551, 0.384, 0.106, 0.043)
    g.box(brass, 0, -0.197, 0.054, 0.443, 0.012, 0.014)
    g.box(zinc, 0, 0.064, 0.182, 0.091, 0.083, 0.19)
    g.face(pecan, 0, 0, 0.312, 0.499, 0.31, 0.049)
    g.face(spruce, 0, -0.028, 0.312, 0.473, 0.275, 0.018)
    g.sign(ivory, "¥  380", 0.058, -0.039, 0.347, 0.279, 0.082)
    g.sign(vellum, "CAFE LATTE", -0.042, -0.039, 0.241, 0.25, 0.039)
    r.place("Cash till", g, 1.022, 0.305, 1.101, key="tea-till")
    r.place(
        "Tea room   /   work light", task_lamp, -2.707, 0.389, 1.101, key="desk-light"
    )
    for i in range(3):
        r.place(
            "High stool", stool, -0.925 + 0.673 * i, -0.568, 0.011, key="stool"
        ).scale = (1, 1, 1.477)
        r.place(
            "Cortado", coffee, -0.941 + i * 0.674, 0.087, 1.103, i * 0.661, key="coffee"
        )
    g = Detail()
    for z in [1.463, 1.921, 2.371]:
        g.box(pecan, -1.503, 2.389, z, 2.276, 0.313, 0.061)
        for j in range(7):
            x = -2.408 + j * 0.288
            g.turn(
                (biscuit, spruce, rose)[j % 3],
                x,
                2.354,
                [(z + 0.031, 0.096), (z + 0.292, 0.096)],
                12,
            )
            g.turn(brass, x, 2.354, [(z + 0.292, 0.099), (z + 0.328, 0.098)], 12)
            g.box(vellum, x, 2.254, z + 0.16, 0.118, 0.026, 0.109)
    g.face(honey, -0.717, 0.526, 3.105, 4.011, 0.669, 0.123)
    g.face(spruce, -0.717, 0.457, 3.105, 3.919, 0.588)
    g.sign(
        vellum,
        "N O R T H     C O U R T    /    喫茶",
        -0.717,
        0.439,
        3.105,
        3.403,
        0.219,
    )
    for x in [-2.499, 1.091]:
        g.rod(iron, (x, 0.549, 3.415), (x, 0.549, 4.311), 0.013)
    r.place("Tea caddies and hanging sign", g)
    for j in [-1, 1]:
        r.place(
            "Round tables",
            lambda: trestle(0.811, 0.978, 0.739),
            -4.592,
            j * 1.379,
            0.009,
            key="tea-table",
        )
        for s in [-1, 1]:
            r.place(
                "Tea room   /   seating",
                chair,
                -4.592,
                j * 1.379 + s * 0.689,
                0.011,
                -s * pi / 2,
                key="recital",
            )
            r.place(
                "Americano",
                coffee,
                -4.638,
                j * 1.379 + s * 0.268,
                0.749,
                -s * pi / 2,
                key="coffee",
            )
    add(
        r,
        "tea-room",
        "North Court café",
        (-3.661, -2.371, 1.507),
        (-0.994, 0.852, 1.874),
        18.5,
    )
    add(
        r,
        "espresso",
        "Ready for the break",
        (-0.381, 1.261, 1.524),
        (0.395, 2.29, 1.271),
        27,
    )


def studio(r):
    for j in range(3):
        r.place(
            "Reference shelf",
            lambda j=j: case(1.643, 2.156, 6, "books", j),
            -2.321 + j * 1.716,
            2.268,
            0.01,
            key=("illustration", j),
        )
        r.place(
            "Restoration desk",
            lambda: trestle(1.676),
            -2.351 + j * 1.741,
            0.425,
            0.009,
            key="restoration",
        )
        r.place(
            "Binding notes",
            lambda j=j: paper_set(j),
            -2.308 + j * 1.74,
            0.405,
            0.78,
            key=("papers", j),
        )
        r.place(
            "Reading light", task_lamp, -2.943 + j * 1.74, 0.457, 0.78, key="desk-light"
        )
        r.place(
            "Workshop seat",
            chair,
            -2.441 + j * 1.74,
            -0.351,
            0.01,
            pi / 2,
            key="recital",
        )
    r.place("North light", easel, -4.584, 1.839, 0.009, 0.463)
    r.place("Fern", planter, -4.965, -1.956, 0.011, key="fern")
    add(
        r,
        "bindery",
        "Illustration studio",
        (-4.43, -2.27, 1.567),
        (-1.368, 0.431, 1.388),
        23,
    )


lower, upper = floorrooms("Lecture theatre", -27, 153, 30, 12)
theatre(lower)
museum(upper)
lower, upper = floorrooms("Tea room", -27, 140.4, 12, 6)
cafe(lower)
studio(upper)

g = Detail()
for x1, x2, y1, y2 in [
    (-39.1, -13, 144.02, 146.76),
    (-38.776, -35.22, 136, 144.31),
    (-18.5, -15.3, 136, 144.381),
    (-31.94, -28.06, 136.74, 137.62),
    (-29.5, -24.5, 146.69, 147.654),
]:
    g.slab(paving, x1, x2, y1, y2, -0.011, 0.038 + 0.001 * (x1 % 5))
lower.place("Paving   /   north court", g, 27, -140.4, -floor)
close()
