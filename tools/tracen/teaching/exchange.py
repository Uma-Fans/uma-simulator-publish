"""Life in the return wings. Each room has its own local floor origin."""

from math import pi

from craft import ivory, mat, teak
from joinery import brass, paper
from school_clubs import societies
from student_rooms import student_services
from teaching.atelier import (
    Detail,
    Site,
    art,
    birch,
    bright,
    ceiling,
    close,
    honey,
    pecan,
    planter,
    seat,
    spruce,
    vellum,
    zinc,
)
from teaching.rooms import woven_floor
from teaching.school import floor, step

wings = globals()["sources"]["districts"]["wings"]
DISTRICT_VIEWS = []
DISTRICT_REFS = {
    "campus-store": "academy/indoors/campus-store/campus-store.png",
    "infirmary": "academy/indoors/infirmary/infirmary-day.png",
    "pastry": "academy/indoors/dessert-event-kitchen/dessert-event-kitchen.png",
}
slip = mat(
    "Workshop • pale stone tiles",
    "ddd4b8",
    0.47,
    grain=24,
    other="d1c4a5",
    bump=0.0012,
    coursing=(0.55, 0.55, "7f8079", 0.003, 0),
    floor=True,
)
Y = (101.57, 109.58, 122.174, 133.491, 144.187)


def envelope(j, finish):
    g = Detail()
    low, high = [(-5.117, 5.14), (-2.612, 2.633), (-5.87, 5.789), (-5.231, 5.215), (-5.273, 5.357)][j]
    if finish == "wood":
        woven_floor(g, -3.916, 3.878, low, high, 0.009)
    else:
        g.slab(slip, -3.916, 3.878, low, high, -0.003, 0.009)
    for y, s in [(high, -1), (low, 1)]:
        for z, h, d, m in [
            (0.093, 0.182, 0.156, pecan),
            (3.916, 0.136, 0.148, honey),
            (4.026, 0.078, 0.208, ivory),
            (4.103, 0.068, 0.253, ivory),
        ]:
            g.box(m, 0, y + s * 0.008, z, 7.827, d, h)
    for s in [-1, 1]:
        for z, h, d, m in [(3.916, 0.12, 0.149, pecan), (4.086, 0.093, 0.24, ivory)]:
            g.box(m, s * 3.844, (low + high) / 2, z, d, high - low, h)
    return g


def setup(room, j, finish="wood"):
    room.place("Interior   /   cornice and floor", lambda: envelope(j, finish), key=("fit", j, finish))
    for y in [0] if j == 1 else [-2.641, 2.482]:
        for x in [-1.893, 1.826]:
            if finish == "wood":
                room.place("Study pendant", ceiling, x, y, key="study-pendant")
            else:
                g = Detail()
                g.rounded(zinc, 0, 0, 4.061, 1.412, 0.428, 0.135, 0.033, 0.006)
                g.rounded(bright, 0, 0, 3.996, 1.383, 0.412, 0.036, 0.033, 0.006)
                room.place("Recessed diffuser", g, x, y, key="diffuser")
            room.light(x, y, 3.239, 95 if j != 1 else 82, width=2.142)
        room.light(
            3.583, y, 2.598, 131, width=2.423, rgb=(0.646, 0.838, 1), night=0, tilt=-1.267, yaw=-pi / 2
        )


def add_view(*spec):
    DISTRICT_VIEWS.append(spec)


def site(side, k, j, label):
    return Site(
        wings,
        ("East" if side == 1 else "West") + " " + str(k + 1) + "   /   " + label,
        (side * 49.377, Y[j], floor + k * step),
        pi if side > 0 else 0,
    )


rooms = {}


def prepare(s, k, j, label, finish="wood"):
    room = site(s, k, j, label)
    rooms[s, k, j] = room
    setup(room, j, finish)
    return room


ward = prepare(-1, 0, 0, "Infirmary")
student_services.infirmary(ward)
add_view(*ward.view("infirmary", "Infirmary", (-2.863, -4.371, 1.535), (1.361, 3.842, 1.563), 21.43))
shop = prepare(-1, 0, 3, "School shop")
student_services.store(shop)
add_view(*shop.view("campus-store", "Campus store", (-1.647, -4.942, 1.504), (0.467, 1.09, 1.356), 18.57))
kitchen = prepare(-1, 0, 4, "Patisserie", "tiles")
student_services.pastry(kitchen)
add_view(*kitchen.view("pastry", "Pastry kitchen", (-0.992, -4.876, 1.54), (0.906, 1.422, 1.433), 19.1))
add_view(
    *kitchen.view("ganache", "A cake for the club fair", (-0.904, -2.69, 1.758), (0.04, -1.735, 1.224), 39)
)
close()

programs = {
    (-1, 1, 0): ("Faculty room", societies.office, (1,)),
    (-1, 1, 3): ("Studio arts", societies.gallery, ()),
    (-1, 1, 4): ("Costume workshop", societies.tailor, (False,)),
    (-1, 2, 0): ("Chamber music", societies.music, (False,)),
    (-1, 2, 3): ("Periodicals", societies.archive, ()),
    (-1, 2, 4): ("Recital room", societies.music, (True,)),
    (1, 0, 3): ("Student services", societies.office, (0,)),
    (1, 0, 4): ("Uniform fitting", societies.tailor, (True,)),
    (1, 1, 3): ("Student press", societies.lab, (2,)),
    (1, 1, 4): ("Race analysis", societies.lab, (0,)),
    (1, 2, 0): ("Guidance", societies.office, (2,)),
    (1, 2, 3): ("Broadcast studio", societies.lab, (1,)),
    (1, 2, 4): ("Student events", societies.lab, (3,)),
}
for coords, (label, fit, options) in programs.items():
    studio = prepare(*coords, label)
    fit(studio, *options)
for side in [-1, 1]:
    for level in range(3):
        societies.wash(prepare(side, level, 1, "Wash suite", "tile"))
        societies.lounge(
            prepare(
                side,
                level,
                2,
                "Passage lounge",
            ),
            level,
        )
for address, key, title, eye, look, lens in [
    ((-1, 2, 4), "recital", "Recital room", (-3.33, -4.732, 1.693), (0.518, 2.116, 1.232), 23),
    ((-1, 2, 0), "concert", "Keys and score", (0.636, 0.393, 1.411), (0.023, 1.516, 0.967), 34),
    ((-1, 1, 3), "printing", "Studio arts", (-0.699, -4.756, 1.451), (0.649, 3.464, 1.519), 22),
    ((1, 0, 3), "student-office", "Student services", (-2.947, -3.743, 1.536), (0.374, 2.138, 1.269), 21),
    ((1, 0, 4), "uniforms", "Uniform fitting room", (-2.501, -3.873, 1.485), (0.697, 2.38, 1.344), 22),
    ((1, 2, 3), "radio", "Campus radio", (-1.409, -0.078, 1.687), (0.037, 2.201, 1.231), 25),
    ((1, 1, 4), "analysis", "Race analysis", (-1.017, -4.783, 1.554), (0.621, 1.649, 1.351), 22),
    ((-1, 1, 4), "sewing", "Costume workshop", (-1.13, -3.631, 1.356), (-1.882, -2.293, 1.018), 32),
]:
    add_view(*rooms[address].view(key, title, eye, look, lens))
close()

# Each nameplate is part of the landing, so it can be found from the public corridor.
titles = {
    -1: [
        ["保健室", "お手洗い", "談話室", "購買部", "製菓実習室"],
        ["職員室", "お手洗い", "談話室", "美術室", "被服室"],
        ["音楽室", "お手洗い", "談話室", "資料室", "演奏室"],
    ],
    1: [
        ["トレーナー室", "お手洗い", "談話室", "学生課", "制服室"],
        ["生徒会室", "お手洗い", "談話室", "新聞部", "分析室"],
        ["進路指導室", "お手洗い", "談話室", "放送室", "実行委員会"],
    ],
}


def marker(jp, en, k):
    g = Detail()
    g.face(pecan, 0, 0.023, 0, 1.026, 0.438, 0.056, 0.049)
    g.face(brass, 0, -0.006, 0, 0.984, 0.401, 0.016, 0.031)
    g.face(spruce, 0, -0.018, 0, 0.961, 0.381, 0.009, 0.028)
    g.sign(paper, jp, 0, -0.024, 0.048, 0.685, 0.131)
    g.sign(vellum, en.upper(), 0, -0.024, -0.094, 0.672, 0.043)
    for s in [-1, 1]:
        g.ell(brass, s * 0.428, -0.025, 0, 0.014, 0.01, 0.014, 8)
    return g


def passage(s, k):
    a = pi / 2 * s
    r = Site(
        wings,
        ("West" if s < 0 else "East") + " " + str(k + 1) + "   /   Picture gallery",
        (s * 55, 0, floor + k * step),
    )
    g = Detail()
    # Seat the tile and its inlays below the deck, including their collision
    # undersides. Match each room finish across the full width of its reveal.
    g.slab(slip, -1.483, 1.462, 96.38, 149.61, -0.03, 0.012)
    for y in (104.63, 110, 125.95, 136.61, 147.27):
        height = (0.007, 0.0155, 0.009)[k] if s > 0 and y == 104.63 else 0.009
        edges = sorted(((s * (53.287 - 55), height), (s * (53.55 - 55), 0.012)))
        (left, low), (right, high) = edges
        g.polygon(teak, [(left, -0.02), (right, -0.02), (right, high), (left, low)], y, 1.437)
    for side in [-1, 1]:
        # Keep the raised band clear of the gallery benches' rear feet.
        for dx, w, m in [(1.17, 0.11, spruce), (1.086, 0.03, honey), (1.014, 0.024, honey)]:
            g.box(m, dx * side, 123, -0.003, w, 53.17, 0.034)
        for z, w, h, m in [(3.922, 0.193, 0.132, pecan), (4.034, 0.276, 0.073, ivory)]:
            g.box(m, side * 1.41, 123, z, w, 53.23, h)
    last = 96.46
    for idx, y in enumerate([104.63, 110, 114.27, 125.95, 136.61, 147.27, 150.59]):
        width = 1.942 if idx == 2 else 0.765
        high = y - width
        for z, u, d, m in [
            (0.104, 0.174, 0.103, teak),
            (0.59, 0.86, 0.04, honey),
            (1.025, 0.092, 0.084, pecan),
            (1.089, 0.037, 0.099, birch),
        ]:
            g.box(m, -s * 1.481, (last + high) / 2, z, d, high - last, u)
        for j in range(round(high - last) + 1):
            g.box(
                pecan,
                -s * 1.442,
                last + (high - last) * j / max(1, round(high - last)),
                0.57,
                0.04,
                0.04,
                0.861,
            )
        last = y + width
        if idx == 6:
            continue
        if idx == 1:
            for dy in [-0.776, 0.776]:
                g.box(teak, -s * 1.526, y + dy, 1.335, 0.222, 0.118, 2.67)
        if idx == 2:
            jp, en = "階段", "Staircase"
        else:
            position = idx - int(idx > 2)
            jp = titles[s][k][position]
            en = (
                rooms[s, k, position].name.split("/")[-1].strip()
                if (s, k, position) in rooms
                else ("Trainer" if k == 0 else "Student council")
            )
        r.place(
            "Wayfinding   /   " + en,
            marker(jp, en, k),
            -s * 1.425,
            y - width - 0.757,
            1.641,
            a,
            key=("nameplate", jp),
        )
        for dy in [-width, width]:
            g.box(honey, -s * 1.46, y + dy, 1.347, 0.119, 0.126, 2.689)
        g.box(honey, -s * 1.46, y, 2.749, 0.13, 2 * width + 0.183, 0.188)
    r.place("Inlaid runner   /   oak panels and architraves", g, key=("passage", s, k if s > 0 else 0))
    for i, y in enumerate(
        [99, 101.29, 106.41, 118.1, 120.34, 122.58, 128.24, 130.42, 132.6, 139.23, 141.41, 143.59]
    ):
        n = (i + k * 3) % 15
        r.place(
            "Exhibition   /   landscape",
            lambda n=n: art(n, 1.64, 1.291),
            -1.425 * s,
            y,
            2.137,
            a,
            key=("passage-print", n),
        )
    for i in range(10):
        y = 98.881 + i * 5.342
        r.place("Green enamel pendant", ceiling, 0, y, key="study-pendant")
        r.light(0, y, 3.218, 97, 2.077, night=57)
    for y in (97.12, 117.08, 134, 148.734):
        # Keep a clear path past the gallery. The smaller species also clears the panelling.
        fern = r.place("Fern", planter, -0.836 * s, y, 0.012, key="fern")
        fern.scale = (0.703, 0.703, 0.862)
    for y in (120.344, 130.42, 141.401):
        r.place("Gallery bench", lambda: seat(2.485, spruce, foot_z=-0.003), -0.968 * s, y, 0.015, a, key="bench-landing")
    if k < 2:
        r.light(-5.7 * s, 114.284, 5.387, 107, night=89)
    return r


for s in [-1, 1]:
    for k in range(3):
        gallery = passage(s, k)
        if (s, k) == (-1, 1):
            add_view(
                *gallery.view(
                    "pictures", "West picture gallery", (-0.889, 125.24, 1.619), (0.113, 133.617, 1.595), 23
                )
            )
add_view(
    *rooms[-1, 0, 2].view("passage", "Through the return", (-2.755, 0.257, 1.609), (0.075, 4.743, 1.51), 21)
)
close()
