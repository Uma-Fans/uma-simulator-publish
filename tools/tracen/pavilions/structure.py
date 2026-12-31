"""Clubhouse plots, shared palette, stairs, roofs and signage."""

from math import pi

from craft import gold, iron, ivory, mat, navy, paving, shade, sill, teak, tile, trim
from joinery import ash, chrome
from pavilions import west_fixtures as f

HOUSES = [
    ("Football", "サッカー部", "locker room", "kit room", "tactics", "media"),
    ("Horticulture", "園芸部", "potting", "nursery", "botany", "flower arranging"),
    ("Fine Arts", "美術部", "painting", "model making", "graphics", "printmaking"),
    ("Music", "音楽部", "piano", "percussion", "recording", "theory"),
    ("Race Analysis", "競走研究部", "analysis", "replay", "staff", "seminar"),
    ("Tea and Letters", "茶道文芸部", "tea", "flower arranging", "letters", "reading"),
    ("Astronomy", "天文部", "optics", "charts", "astronomy", "calculations"),
]
PLOTS = [(-149, y, 0.628) for y in (79, 100, 121, 142)] + [(-104, y, 0.0) for y in (103, 126, 148)]
COLORS = [f.blue, f.leaf, f.peach, f.rose, f.satin, f.moss, navy]
STORY = 3.48
LOW = 0.249
VELVET = f.velvet
palette = (f.rose, f.sun, navy, f.leaf, f.peach, f.blossom)
twilight = mat("West • amber lamp", "ffc35a", 0.4, glow=0.41, night=2.8)
slate = mat("West • deep blue ink", "1a2a4a", 0.4)
screen = mat("West • monitor", "304269", 0.32, glow=0.39, night=1.2)
turquoise = mat("West • blue LED", "7cecff", 0.29, glow=0.5)
terra = mat("West • baked clay", "bf7752", 0.41, grain=48, other="dc9c6f", bump=0.00066)


def stair_guard(g):
    # The steel rods frame a solid infill up to the oak grip. The large
    # independent faces also survive the campus collision area cutoff.
    high = LOW + STORY
    for s in (-1, 1):
        g.box(ivory, s, 1.041, high + 0.517, 0.022, 3.352, 1.034)
    g.box(ivory, 0, -0.635, high + 0.517, 1.978, 0.022, 1.034)


def pavilion_and_stair(g):
    # The floor opening follows the rise above the seventh tread. A transverse
    # landing behind the stair serves both workshops on the upper level.
    g.slab(shade, -9.21, 9.21, -4.49, 4.49, 0, LOW - 0.024)
    g.slab(f.pine, -9.18, 9.18, -4.46, 4.46, LOW - 0.024, LOW)
    high = LOW + STORY
    for x1, x2, y1, y2 in [
        (-9.29, -1.001, -4.55, 4.55),
        (1.001, 9.29, -4.55, 4.55),
        (-1.001, 1.001, -4.55, -0.623),
        (-1.001, 1.001, 2.717, 4.55),
    ]:
        g.slab(ivory, x1, x2, y1, y2, high - 0.27, high - 0.024)
        g.slab(f.pine, x1, x2, y1, y2, high - 0.024, high)
    f.stair(g, 0, -2.249, 1.96, LOW, STORY, 4.966, 20)
    for x in (-1, 1):
        f.barrier(g, x, -0.635, x, 2.717, high)
    f.barrier(g, -1, -0.635, 1, -0.635, high)
    # The clear front and back landings connect both rooms on each storey.
    for level in range(2):
        z = LOW + level * STORY
        for s in (-1, 1):
            windows = []
            for j in range(7):
                x = (j - 3) * 2.51
                if not level and j == 3 and s == -1:
                    windows.append((0, 2.314, 0, 2.79, "entry"))
                else:
                    windows.append((x, 1.853, 0.831, 2.77, "window"))
            f.wall(g, (0, s * 4.316), 18.218, z, 3.211, windows, a=0 if s < 0 else pi)
            f.wall(
                g,
                (s * 9.016, 0),
                8.441,
                z,
                3.211,
                [(j * 2.721, 1.827, 0.831, 2.77, "window") for j in (-1, 0, 1)],
                a=s * pi / 2,
            )
            # A recessed pair of broad doorways at each end of the stair's spine.
            f.wall(
                g,
                (s * 1.251, 0),
                8.47,
                z,
                3.211,
                [(v, 1.458, 0, 2.616, "gap") for v in (-3.118, 3.118)],
                m=ivory,
                frame=f.satin,
                a=pi / 2,
            )
            for v in (-3.118, 3.118):
                g.box(ash, 1.251 * s, v, z + 2.61, 0.228, 1.583, 0.086)
                for t in (-1, 1):
                    g.box(ash, 1.251 * s, v + 0.719 * t, z + 1.297, 0.226, 0.081, 2.588)
            g.box(teak, s * 1.355, 0, z + 0.071, 0.066, 4.803, 0.136)
            for d in (0.108, 0.832):
                g.box(teak, s * 8.891, 0, z + d, 0.052, 8.488, 0.075)
                if level or s > 0:
                    g.box(teak, 0, s * 4.189, z + d, 17.87, 0.051, 0.075)
            g.box(f.verdigris, 0, s * 4.481, z + 3.197, 18.644, 0.194, 0.15)
            g.box(trim, 0, s * 4.518, z + 3.329, 18.815, 0.218, 0.13)
            g.box(f.verdigris, s * 9.199, 0, z + 3.197, 0.278, 8.9, 0.15)
            g.box(trim, s * 9.239, 0, z + 3.329, 0.295, 8.9, 0.13)
            for j in range(8):
                g.box(shade, (j - 3.5) * 2.51, s * 4.52, z + 1.566, 0.152, 0.362, 3.128)
    # Narrow entrance canopy with a seam-folded top, round downlights and stays.
    g.box(navy, 0, -5.372, LOW + 2.919, 3.81, 2.156, 0.144)
    g.box(f.verdigris, 0, -5.372, LOW + 3.008, 3.935, 2.241, 0.055)
    for i in range(13):
        g.box(sill, (i - 6) * 0.303, -5.372, LOW + 3.043, 0.015, 2.201, 0.03)
    for s in (-1, 1):
        g.turn(f.glow, s * 0.982, -5.749, [(LOW + 2.832, 0.128), (LOW + 2.849, 0.128)], 16)
        g.rod(f.satin, (1.81 * s, -4.53, 2.30), (1.81 * s, -5.957, LOW + 2.873), 0.042)
        x = 9.265 * s
        g.rod(f.verdigris, (x, -4.095, 0.193), (x, -4.095, 7.527), 0.068, 12)
        for z in (0.314, 1.534, 3.136, 5.378, 6.99):
            g.turn(sill, x, -4.095, [(z, 0.078), (z + 0.035, 0.078)], 12)
            g.box(sill, s * 9.163, -4.095, z, 0.146, 0.036, 0.046)
    g.slab(shade, -1.944, 1.944, -6.746, -4.422, 0.038, 0.147)
    g.slab(ivory, -1.944, 1.944, -6.363, -4.46, 0.147, LOW)
    for z, y in ((0.147, -6.706), (LOW, -6.319)):
        g.box(f.verdigris, 0, y, z, 3.859, 0.031, 0.004)
    g.slab(tile, -1.64, 1.64, -10.12, -6.239, -0.024, 0.038)
    g.slab(paving, -9.53, 9.53, -6.89, -4.442, -0.015, 0.039)


def zinc_roof(g):
    g.box(ivory, 0, 0, 7.063, 18.958, 9.322, 0.244)
    g.box(f.verdigris, 0, 0, 7.211, 18.936, 9.399, 0.109)
    for s in (-1, 1):
        g.box(ivory, 0, 4.527 * s, 7.429, 18.559, 0.176, 0.376)
        g.box(ivory, 9.184 * s, 0, 7.429, 0.191, 8.897, 0.376)
        g.box(trim, 0, 4.527 * s, 7.624, 18.651, 0.248, 0.054)
        g.box(trim, 9.184 * s, 0, 7.624, 0.248, 8.886, 0.054)
        for j in range(2):
            x = 4.861 * s + 0.361
            y = 1.793 * j - 0.151
            g.box(sill, x, y, 7.612, 1.736, 1.23, 0.711)
            g.frustum(trim, x, y, 7.961, 8.074, 1.834, 1.34, 1.682, 1.223)
            for i in range(7):
                g.box(f.verdigris, x, y, 7.371 + i * 0.083, 1.785, 1.293, 0.035)
            g.turn(iron, x, y, [(8.073, 0.443), (8.096, 0.443)], 24)
            for i in range(10):
                g.box(chrome, x, y, 8.104, 0.864, 0.017, 0.014, i * pi / 10)
    for i in range(22):
        g.box(sill, (i - 10.5) * 0.836, 0, 7.272, 0.021, 8.918, 0.031)


def lodge_sign(g, idx):
    word, jp, *_ = HOUSES[idx]
    m = COLORS[idx]
    g.rounded(m, 0, 0, 0, 2.741, 0.124, 0.508, 0.026, 0.01)
    g.box(gold, 0, -0.066, -0.214, 2.671, 0.012, 0.013)
    g.box(gold, -0.857, -0.069, 0, 0.013, 0.014, 0.369)
    f.label(g, trim, jp, 0.251, -0.064, 0.074, 0.148)
    f.label(g, trim, word.upper(), 0.251, -0.064, -0.103, 0.085)
    f.label(g, gold, chr(idx + 65), -1.122, -0.064, 0.007, 0.245)


def west_directory(g):
    for s in (-1, 1):
        g.turn(iron, s * 0.886, 0, [(0, 0.081), (0.17, 0.081), (0.185, 0.043), (2.01, 0.043)], 12)
    g.box(teak, 0, 0, 1.33, 1.837, 0.129, 1.491)
    g.box(ivory, 0, -0.069, 1.33, 1.747, 0.021, 1.401)
    g.box(navy, 0, -0.088, 1.87, 1.741, 0.033, 0.314)
    f.label(g, trim, "西地区   /   WEST CAMPUS", 0, -0.106, 1.871, 0.096)
    for i, (_, jp, *_) in enumerate(HOUSES):
        z = 1.607 - 0.144 * i
        g.box(COLORS[i], -0.664, -0.093, z, 0.113, 0.026, 0.115)
        f.label(g, trim, chr(65 + i), -0.664, -0.108, z, 0.075)
        f.label(g, iron, jp, -0.238, -0.083, z, 0.083)
        f.label(g, navy, HOUSES[i][0].upper(), 0.368, -0.083, z, 0.042)
        g.box(sill, 0, -0.082, z - 0.073, 1.561, 0.003, 0.004)
