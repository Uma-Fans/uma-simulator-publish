"""West academy workshops. Seven two-storey houses, one continuous stair per house."""

from math import cos, pi, sin

from craft import bronze, iron, lamp, teak
from joinery import ash, maple
from pavilions import west_fixtures as f
from pavilions.arts import (
    brush_pot,
    console,
    easel,
    landscape,
    music_stand,
    pavilion_model,
    percussion,
    speakers,
    upright_piano,
)
from pavilions.astronomy import celestial_rim, orrery, planetarium, refractor
from pavilions.fixtures import (
    articulated_lamp,
    blinds,
    foliage_tray,
    kit_hooks,
    rests,
    room_notice,
    screen_station,
    woven_rug,
)
from pavilions.structure import (
    HOUSES,
    LOW,
    PLOTS,
    STORY,
    VELVET,
    lodge_sign,
    pavilion_and_stair,
    stair_guard,
    terra,
    west_directory,
    zinc_roof,
)
from teaching import reading_room

__all__ = [
    "articulated_lamp",
    "foliage_tray",
    "garden_paths",
    "houses",
    "kit_hooks",
    "landscape",
    "paper_screen",
    "room",
    "screen_station",
    "studies",
    "tatami",
    "tea_setting",
    "view",
    "woven_rug",
]


def tea_setting(g):
    g.rounded(teak, 0, 0, 0.296, 1.612, 0.739, 0.049, 0.064, 0.009)
    for s in (-1, 1):
        for t in (-1, 1):
            g.frustum(teak, 0.668 * s, 0.247 * t, 0.004, 0.28, 0.048, 0.048, 0.071, 0.071)
            g.rounded(VELVET, 0.377 * s, 0.671 * t, 0.052, 0.57, 0.522, 0.104, 0.079, 0.041)
    g.box(f.rose, 0, 0, 0.323, 0.425, 0.721, 0.006)
    g.turn(f.ebony, 0, 0, [(0.326, 0.071), (0.354, 0.102), (0.471, 0.119), (0.516, 0.081), (0.523, 0.08)], 24)
    g.turn(f.ebony, 0, 0, [(0.523, 0.091), (0.539, 0.064), (0.552, 0.018), (0.569, 0.024)], 20)
    for s in (-1, 1):
        g.rod(bronze, (0.095 * s, 0, 0.458), (0.155 * s, 0, 0.458), 0.011, 8)
        g.ell(teak, 0.151 * s, 0, 0.459, 0.012, 0.014, 0.017, 9)
    g.arch(teak, 0, 0, 0.461, 0.147, 0.197, 0.012, 0.016, 26)
    g.rod(f.ebony, (0.064, 0, 0.415), (0.188, 0, 0.547), 0.046, 14, 0.019)
    g.rod(iron, (0.187, 0, 0.546), (0.19, 0, 0.549), 0.014, 14)
    for j in range(3):
        g.turn(bronze, 0, 0, [(0.346 + j * 0.005, 0.098 + j * 0.003), (0.348 + j * 0.005, 0.099 + j * 0.003)], 24)
    for side in (-1, 1):
        g.rounded(ash, 0.668 * side, 0, 0.333, 0.036, 0.179, 0.027, 0.007, 0.004)
        for i in (-1, 1):
            g.rod(maple, (0.524 * side, 0.009 * i, 0.356), (0.729 * side, 0.019 * i, 0.356), 0.005, 7, 0.007)
    for s in (-1, 1):
        for t in (-1, 1):
            x, y = 0.391 * s, 0.207 * t
            g.turn(
                f.moss,
                x,
                y,
                [
                    (0.321, 0.055),
                    (0.337, 0.051),
                    (0.381, 0.075),
                    (0.414, 0.078),
                    (0.414, 0.074),
                    (0.354, 0.048),
                ],
                18,
            )
            g.turn(terra, x, y, [(0.391, 0.069), (0.396, 0.072)], 18)
            g.box(maple, x + s * 0.127, y, 0.327, 0.082, 0.129, 0.013)
            g.ell(f.blossom, x + s * 0.127, y, 0.363, 0.033, 0.036, 0.033, 9)


def tatami(g):
    for j in range(6):
        for i in range(3):
            x = (i - 1) * 1.768
            y = (j - 2.5) * 0.884
            g.box(f.straw, x, y, 0.034, 1.765, 0.881, 0.068)
            for s in (-1, 1):
                g.box(f.moss, x, y + 0.425 * s, 0.069, 1.762, 0.028, 0.003)
    for s in (-1, 1):
        g.box(teak, 2.667 * s, 0, 0.036, 0.031, 5.39, 0.072)
        g.box(teak, 0, 2.667 * s, 0.036, 5.309, 0.031, 0.072)


def paper_screen(g):
    for j in (-1, 0, 1):
        k = len(g.v)
        g.box(f.canvas, 0, 0, 1.03, 0.822, 0.021, 1.928)
        for i in range(6):
            g.box(teak, (i - 2.5) * 0.166, 0, 1.04, 0.039 if i in (0, 5) else 0.013, 0.047, 1.991)
        for i in range(9):
            g.box(teak, 0, 0, 0.085 + i * 0.241, 0.835, 0.046, 0.024)
        a = (-1 if j == 0 else 1) * 0.387
        g.transform(k, lambda x, y, z, j=j, a=a: (j * 0.781 + x * cos(a) - y * sin(a), x * sin(a) + y * cos(a), z))


def room(site, use, seed):
    """Fit out one of the two workshops off a landing. Local origin is the floor center."""
    p = site.part
    site.lit(0, -1.93, 3.204, 148)
    site.lit(0, 1.92, 3.204, 148)
    inner = 1 if seed % 17 % 2 == 0 else -1
    if use in ("astronomy", "optics", "charts"):
        p(planetarium, inner * 3.776, 1.32, 1.822, -inner * pi / 2)
    elif use not in (
        "kit room",
        "potting",
        "reading",
        "staff",
        "replay",
        "tactics",
        "letters",
        "printmaking",
    ):
        p(room_notice, inner * 3.776, 0.993, 1.869, -inner * pi / 2, use)
    site.green(2.719 if inner > 0 else 3.126, 3.784, 0, seed, 1.27)
    if use != "nursery":
        site.green(-2.614 if inner < 0 else -3.114, -3.77, 0, seed + 1, 1.32)

    def desk(y, j, seats=2):
        p(f.workbench, 0, y)
        for k in range(seats):
            x = 0.561 * (k * 2 - seats + 1)
            site.stool(x, y - 0.814, 0, pi + 0.023 * cos(seed + k))
        if j >= 0:
            site.work(-0.519, y - 0.219, 0.8, 0.05, j)
            p(articulated_lamp, 0.868, y + 0.294, 0.8)
            p(reading_room._stack, 0.647, y + 0.027, 0.8, 0.042, j % 4)

    def storage(n=3):
        for x in (-1.106, 1.106):
            p(f.tall_shelves, x, 3.713, 0, 0, n)

    if use == "locker room":
        for s in (-1, 1):
            for x in (-1.19, 1.19):
                p(f.team_lockers, x, s * 3.737, 0, 0 if s > 0 else pi)
                p(f.slat_bench, x, s * 2.366)
            p(f.drinks, s * 1.161, 2.36 * s, 0.478)
        p(f.slat_bench, 0, 0, 0, pi / 2)
        p(f.soccer_ball, 0.45, -0.5, 0.112)
        p(f.soccer_ball, 0.63, -0.73, 0.112, 0.38)
        p(f.canteen, -3.156, 0, 0, pi / 2)
    elif use == "kit room":
        storage(0)
        p(f.tall_shelves, 3.131, 1.32, 0, -pi / 2, 2)
        p(f.tall_shelves, 3.131, -1.32, 0, -pi / 2, 0)
        p(f.scoreboard, -1.16, 0.32, 0, -0.056)
        f.ball_cart(site, 1.05, -0.921, 0)
        p(f.soccer_ball, 0.226, -1.714, 0.112, 2.9)
        p(f.soccer_ball, -0.034, -1.729, 0.112, 0.554)
        p(f.slat_bench, -1.562, -1.203)
        p(f.drinks, -1.963, -1.175, 0.478)
        for i in range(4):
            p(f.marker_cone, 2.516, -1.371 + i * 0.432)
    elif use in ("tactics", "replay"):
        p(f.tactics, 0, 2.588)
        for y in (0.378, -0.634, -1.712):
            for j in range(4):
                site.stool((j - 1.5) * 0.963, y, 0, pi + 0.03 * sin(j))
        p(f.tall_shelves, 3.091, 0, 0, -pi / 2, 2)
        p(f.slat_bench, 2.28, 1.695, 0, pi / 2)
    elif use in ("potting", "nursery", "flower arranging"):
        p(f.canteen, 0.06, 3.723)
        for v in (-1, 1):
            y = 1.335 * v
            desk(y, -1, 1)
            p(foliage_tray, 0.056, y, 0.8, 0, int(v > 0))
            p(f.tall_shelves, v * 3.211, 0.84 * v, 0, -v * pi / 2, 1)
        if use == "nursery":
            for i in (-1, 0, 1):
                p(foliage_tray, i * 1.811, -3.706, 0, 0, i % 2)
    elif use in ("painting", "printmaking", "model making"):
        p(f.canteen, 0, 3.723)
        for i in (-1, 0, 1):
            p(easel, i * 1.963, 1.653 - 0.337 * abs(i), 0, i * 0.308, (seed + i) % 3)
        desk(-1.373, -1)
        p(brush_pot, -0.919, -1.182, 0.8)
        if use == "model making":
            p(pavilion_model, 0, -1.38, 0.8, 0.082)
        else:
            site.work(-0.483, -1.54, 0.8, 0.022, 0)
            p(brush_pot, 0.892, -1.338, 0.8)
            p(reading_room._stack, 0.578, -1.374, 0.8, 0.168, 2)
        p(f.tall_shelves, 3.169, -1.237, 0, -pi / 2, 3)
    elif use in ("piano", "percussion"):
        p(upright_piano, -1.442 if use == "piano" else 1.351, 2.756)
        p(woven_rug, 1.262 if use == "piano" else -1.499, 1.461)
        p(music_stand, -0.343 if use == "piano" else 0.337, 0.548, 0, 0.212)
        p(percussion, 1.281 if use == "piano" else -1.529, 1.463)
        p(speakers, -2.764, 2.848)
        p(speakers, 2.768, 2.848)
        p(f.long_settee, 0.384, -2.242, 0, pi)
        p(f.slat_bench, -2.594, -0.693, 0, pi / 2)
        p(f.drinks, -2.594, -0.787, 0.479, pi / 2)
        p(f.tall_shelves, 3.194, -1.426, 0, -pi / 2, 3)
    elif use in ("graphics", "analysis", "media", "recording"):
        storage()
        for v in (-1, 1):
            y = v * 1.429
            desk(y, -1)
            for k in (-1, 1):
                x = k * 0.54
                variant = {"graphics": 1, "media": 3, "recording": 2, "analysis": 0}[use]
                if use == "recording" and k == 1:
                    p(console, x, y, 0.8)
                else:
                    p(screen_station, x, y, 0.8, 0, variant)
        for s in (-1, 1):
            if use in ("recording", "media"):
                p(speakers, s * 2.22, 0.91, 0, s * 0.532)
            else:
                p(f.slat_bench, s * 2.754, 0.068, 0, -s * pi / 2)
    elif use == "tea":
        p(tatami)
        for i in (-1, 1):
            p(tea_setting, 0, i * 1.237, 0.072)
            p(paper_screen, i * 2.106, 0.512 * i, 0.072, -pi / 2)
        p(foliage_tray, 0.594, 3.671, 0, 0, 1)
        p(foliage_tray, -1.27, 3.671, 0, 0, 0)
    elif use in ("astronomy", "optics"):
        for i in (-1, 1):
            p(refractor, 1.967 * i, 1.959, 0, 1.26 + 0.569 * i)
            p(f.tall_shelves, i * 3.169, -0.516, 0, -i * pi / 2, 2)
        desk(-1.333, -1)
        p(orrery, 0, -1.356, 0.8)
        p(celestial_rim, 0, -1.356, 0.8)
        p(reading_room._stack, 0.868, -1.499, 0.8, 0.239, 1)
        p(articulated_lamp, -0.869, -0.944, 0.8)
    else:
        # Study rooms include a catalogue, reference papers and field notebooks.
        storage()
        for row in (-1, 1):
            variant = {
                "letters": 2,
                "reading": 2,
                "seminar": 1,
                "staff": 1,
                "charts": 1,
                "theory": 2,
                "botany": 0,
                "calculations": 1,
            }[use]
            y = 1.411 * row
            desk(y, variant)
            if use in ("charts", "calculations"):
                p(screen_station, 0.062, y + 0.147, 0.8, 0, 1)
            if use == "botany":
                site.green(0.133, y + 0.123, 0.8, 1, 1)
        if use == "theory":
            p(upright_piano, 2.842, 0.138, 0, -pi / 2)
        elif use in ("letters", "reading", "seminar"):
            p(f.long_settee, 2.956, -0.177, 0, -pi / 2)
        else:
            p(f.canteen, 3.17, 0, 0, -pi / 2)
        p(f.slat_bench, -2.781, -0.117, 0, pi / 2)
        p(f.drinks, -2.781, 0.33, 0.478, pi / 2)


def houses(parent):
    for i, (x, y, a) in enumerate(PLOTS):
        name, jp, *roles = HOUSES[i]
        scene = f.Site(parent, f"{chr(i + 65)}   /   {jp}   /   {name}", (x, y, 0), a)
        scene.part(pavilion_and_stair, rounding=0.004)
        scene.part(stair_guard)
        scene.part(blinds, 0, 0, 0, 0, i)
        scene.part(zinc_roof)
        scene.part(lodge_sign, 0, -6.536, 3.298, 0, i)
        scene.part(f.slat_bench, -4.911, -5.362, 0.039)
        scene.part(foliage_tray, 4.894, -5.24, 0.039, 0, i % 2)
        scene.part(foliage_tray, 6.704, -5.24, 0.039, 0, (i + 1) % 2)
        scene.green(-2.661, -5.383, 0.039, i, 1.836)
        scene.lit(0, -3.237, LOW + 3.205, 69)
        scene.lit(0, 3.513, LOW + STORY + 3.205, 71)
        for j, space in enumerate(roles):
            level = j // 2
            side = 1 if j % 2 else -1
            study = f.Site(
                scene.c,
                f"{chr(i + 65)}{level + 1}{j % 2 + 1}   /   {space.title()}",
                scene.p(5.171 * side, 0, LOW + STORY * level),
                a,
            )
            room(study, space, 17 * i + j)


def garden_paths(group, garden):
    s = f.Site(group, "Walks   /   Information boards and pergolas")
    for x, y in ((-131.56, 70.27), (-123.379, 117.846)):
        s.part(west_directory, x, y, 0.006)
    for y in (81, 104, 126, 148):
        for side in (-1, 1):
            x = -127.5 + side * 5.16
            s.part(rests, x, y, 0, -side * pi / 2)
            s.part(f.slat_bench, x, y, 0.087, -side * pi / 2, 0.0015)
            s.part(foliage_tray, x, y - 2.54, 0, -side * pi / 2, 1)
            s.part(foliage_tray, x, y + 2.54, 0, -side * pi / 2, 0)
            for j in (-1, 1):
                s.part(f.cottage_border, x + side * 1.033, y + 1.416 * j, 0.003, pi / 2)
            garden["place"]("West   /   Lantern", garden["street_head"], group, (x - side * 1.663, y - 2.325, 3.938))
            lamp("Club walk light", group, (x - side * 1.663, y - 2.325, 3.93), 0, 134, (1, 0.79, 0.554), 0.35)


def view(k, title, i, pos, target, lens):
    x, y, a = PLOTS[i]

    def point(p):
        u, v, w = p
        return x + u * cos(a) - v * sin(a), y + u * sin(a) + v * cos(a), w

    return k, title, point(pos), point(target), lens


def studies():
    return [
        view("teamkit", "Football equipment room", 0, (2.506, -3.641, 1.468), (5.647, 0.141, 1.291), 22),
        view("pavilion", "West workshops", 4, (-7.124, -15.503, 1.584), (-0.159, -3.223, 3.893), 17.65),
        view("atelier", "Art workshop", 2, (-2.625, -3.846, 1.791), (-5.784, 0.683, 1.479), 24),
        view("music", "Music ensemble", 3, (-6.943, -2.047, 1.694), (-4.996, 2.027, 1.137), 26),
        view("teahouse", "Tea ceremony", 5, (-7.529, -3.54, 1.345), (-4.928, 0.183, 1.104), 23),
        view("orrery", "Astronomy club", 6, (-4.467, -3.717, 5.693), (-5.328, -0.608, 4.924), 31),
    ]
