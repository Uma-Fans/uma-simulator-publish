"""From the outer road to the visitors' lodge, cycling sheds and map."""

from math import cos, pi, sin

from craft import brick, bulb, gold, iron, ivory, lime, paving, roof, shade, tile
from grounds.wayfinding import (
    asphalt,
    bench,
    bin_pair,
    map_panel,
    rack,
    shelter,
    smoke,
    walkgreen,
)
from joinery import chair, ink, paper
from school_clubs.societies import paper_set, terminal
from teaching.atelier import (
    Detail,
    Site,
    birch,
    cabinet,
    close,
    graphite,
    honey,
    lemon,
    navy,
    pecan,
    planter,
    rose,
    spruce,
    task_lamp,
    trestle,
    vellum,
    zinc,
)

sources = globals()["sources"]
grounds = sources["districts"]["grounds"]
tree = sources["garden"]["tree"]
street = Site(grounds, "Street   /   stops and school crossing")
visitors = Site(grounds, "Main gate   /   visitor facilities")
DISTRICT_VIEWS = []
DISTRICT_REFS = {"guide": "overview/campus-guide-board.webp"}


def walk_height(x1):
    return 0.032 + 0.00013 * (x1 % 4)


def signal():
    g = Detail()
    g.turn(
        zinc,
        0,
        0,
        [(0, 0.174), (0.229, 0.176), (0.246, 0.133), (1.247, 0.124), (1.292, 0.105), (3.827, 0.084)],
        16,
    )
    g.turn(iron, 0, 0, [(3.817, 0.09), (3.917, 0.087), (3.961, 0.023)], 12)
    g.box(zinc, 0, -0.238, 2.887, 0.176, 0.432, 0.134)
    g.face(iron, 0, -0.403, 2.978, 0.504, 0.915, 0.21, 0.039)
    g.face(graphite, 0, -0.516, 2.972, 0.464, 0.865, 0.025, 0.033)
    for i, m in enumerate([walkgreen, rose]):
        z = 2.784 + i * 0.396
        g.rod(iron, (0, -0.518, z), (0, -0.563, z), 0.184, 28)
        g.rod(graphite, (0, -0.56, z), (0, -0.568, z), 0.166, 28)
        g.rod(m, (0, -0.569, z + 0.104), (0, -0.577, z + 0.104), 0.031, 11)
        g.box(m, 0, -0.572, z + 0.014, 0.049, 0.011, 0.114)
        for s in [-1, 1]:
            g.rod(m, (0, -0.57, z - 0.027), (s * (0.074 - 0.046 * i), -0.57, z - 0.118), 0.014, 6)
            g.rod(m, (0, -0.57, z + 0.053), (s * (0.098 - 0.046 * i), -0.57, z - 0.014), 0.012, 6)
        g.box(iron, 0, -0.629, z + 0.181, 0.382, 0.216, 0.021)
    g.face(lemon, 0, -0.143, 1.189, 0.227, 0.394, 0.175, 0.027)
    g.face(ink, 0, -0.237, 1.219, 0.177, 0.254, 0.018, 0.012)
    g.rod(rose, (0, -0.242, 1.187), (0, -0.268, 1.187), 0.061, 16)
    g.sign(paper, "おす", 0, -0.249, 1.306, 0.104, 0.041)
    return g


def crossing():
    for a, x, y in [(0, -3.666, -5.594), (pi, 3.666, -22.316)]:
        street.place("Crossing   /   push button and signal", signal, x, y, 0.042, a, key="crossing")
    g = Detail()
    # Retain the spine at the two stops, detouring past the cast-iron
    # grates with a pair of raised warning pads on each corner.
    for side in (-1, 1):
        for left, right, y in (
            (3.49, 10.952, -4.961),
            (11.302, 14.745, -5.29),
            (15.095, 244.78, -4.961),
            (4.169, 244.78, -22.42),
        ):
            count = round((right - left) / 3)
            step = (right - left) / count
            for n in range(count):
                x = side * (left + step * (n + 0.5))
                g.box(lemon, x, y, 0.049, step - 0.007, 0.341, 0.011)
                for j in range(4):
                    g.box(vellum, x, y + (j - 1.5) * 0.083, 0.057, step - 0.061, 0.026, 0.007)
        for x in (11.127, 14.92):
            g.box(lemon, x * side, -5.123, 0.052, 0.348, 0.676, 0.012)
            for i in range(4):
                for j in range(7):
                    g.turn(
                        vellum,
                        x * side + (i - 1.5) * 0.076,
                        -5.123 + (j - 3) * 0.087,
                        [(0.058, 0.017), (0.066, 0.013)],
                        6,
                    )
    for x in [-2.79, -1.421, -0.052, 1.317, 2.686]:
        for y in [-5.334, -22.352]:
            g.box(lemon, x, y, 0.051, 1.357, 0.759, 0.018)
            for i in range(14):
                for j in range(8):
                    g.turn(
                        vellum,
                        x + (i - 6.5) * 0.095,
                        y + (j - 3.5) * 0.094,
                        [(0.06, 0.018), (0.068, 0.013)],
                        6,
                    )
    for x in [-5.526, 5.526, -13.5, 13.5]:
        for y in [-5.672, -22.056]:
            g.turn(
                iron,
                x,
                y,
                [
                    (0.036, 0.137),
                    (0.076, 0.138),
                    (0.11, 0.086),
                    (0.864, 0.074),
                    (0.918, 0.049),
                    (0.93, 0.014),
                ],
                12,
            )
            g.turn(lemon, x, y, [(0.732, 0.087), (0.792, 0.087)], 12)
    for s in [-1, 1]:
        g.box(paper, -s * 5.486, -13.86 + s * 3.924, 0.029, 0.498, 6.853, 0.004)
        for j in range(2, 27):
            x = s * (8.4 * j)
            for side in [-1, 1]:
                g.box(paper, x, -13.86 + side * 3.947, 0.028, 2.983, 0.098, 0.004)
        for i in range(1, 7):
            x = s * 31.42 * i
            y = -13.86 + 2.099 * s
            g.turn(ink, x, y, [(0.021, 0.347), (0.024, 0.353)], 28)
            g.turn(iron, x, y, [(0.025, 0.322), (0.031, 0.326)], 28)
            for t in range(-4, 5):
                g.box(zinc, x + 0.061 * t, y, 0.033, 0.013, 0.522 - 0.015 * t * t, 0.003)
    street.place("Tactile paving   /   warning domes, lane stripes and covers", g)
    for s in [-1, 1]:
        for i in range(9):
            x = s * (21.7 + 25.68 * i)
            y = -5.51
            if i == 0 and s < 0:
                continue
            g = Detail()
            g.turn(zinc, 0, 0, [(0, 0.168), (0.225, 0.168), (0.242, 0.111), (6.384, 0.083)])
            g.pipe(
                zinc,
                [
                    (0, 0, 5.257),
                    (0, -0.056, 5.912),
                    (0, -0.249, 6.363),
                    (0, -0.616, 6.646),
                    (0, -1.286, 6.759),
                    (0, -2.014, 6.76),
                ],
                0.061,
                9,
            )
            g.rounded(zinc, 0, -2.18, 6.72, 0.422, 1.252, 0.133, 0.144, 0.027)
            g.rounded(bulb, 0, -2.194, 6.641, 0.376, 1.091, 0.061, 0.172, 0.014)
            street.place("Street lantern   /   outreach", g, x, y, 0.034, key="streetlight")
            street.light(x, y - 2.18, 6.582, 0, 1.981, night=221)
            if i > 4:
                tree(x, -3.117, 9.143 + i * 0.341, 17014 + i + 8 * s, group=street.coll)
    for s in [-1, 1]:
        g = Detail()
        g.slab(paving, 176 * s, 245 * s, -6, 0, -0.026, 0.041)
        street.place("Outer walk   /   western and eastern streets", g)
    shelter(street, -38, -3.407)
    shelter(street, 49, -23.793, pi)
    DISTRICT_VIEWS.extend(
        [
            street.view(
                "departures", "At the academy stop", (-28.201, -5.665, 1.521), (-35.143, -3.369, 1.714), 29
            ),
            street.view(
                "approach", "The school crossing", (-9.176, -20.74, 1.563), (1.724, 1.031, 2.317), 26, 0.058
            ),
        ]
    )


def lodge():
    r = Site(grounds, "Gate lodge   /   information and lost property", (22.241, 11.227, 0.104), -pi / 2)
    g = Detail()
    g.box(shade, 0, 0, -0.023, 5.349, 4.224, 0.128)
    g.box(pecan, 0, 0, 0.026, 5.051, 4.105, 0.077)
    g.box(lime, 0, 1.939, 1.661, 5.083, 0.171, 3.238)
    for x in [-2.446, 2.446]:
        g.box(brick, x, 0, 0.523, 0.221, 3.945, 0.944)
        g.box(ivory, x, 0, 1.019, 0.269, 4.01, 0.105)
        g.box(smoke, x, 0, 1.989, 0.024, 3.868, 1.854)
        for j in range(6):
            g.box(spruce, x, -1.893 + j * 0.758, 1.963, 0.114, 0.078, 1.973)
        g.box(spruce, x, 0, 2.485, 0.122, 3.864, 0.083)
        g.box(ivory, x, 0, 3.064, 0.236, 3.997, 0.321)
    for x in [-2.42, 2.42, 0.549, 1.956]:
        g.box(ivory, x, -1.918, 1.552, 0.267, 0.291, 3.021)
        g.box(shade, x, -1.918, 0.261, 0.357, 0.393, 0.517)
    g.box(brick, -0.944, -1.929, 0.517, 2.928, 0.176, 0.973)
    g.box(honey, -0.944, -1.934, 1.035, 3.106, 0.661, 0.119)
    g.box(spruce, 0, -1.92, 2.778, 5.046, 0.182, 0.171)
    for i in range(5):
        g.box(spruce, -2.294 + i * 0.662, -1.901, 2.439, 0.073, 0.128, 0.527)
    g.box(smoke, -0.982, -1.872, 2.449, 2.571, 0.032, 0.611)
    for s in [-1, 1]:
        g.box(smoke, -0.946 + s * 0.911, -1.904, 1.66, 0.877, 0.024, 1.134)
        for t in [-1, 1]:
            g.box(spruce, -0.946 + s * 0.906 + t * 0.451, -1.911, 1.66, 0.071, 0.106, 1.15)
    g.box(spruce, 0, -1.929, 2.214, 5.017, 0.145, 0.089)
    g.box(ivory, 0, 0, 3.129, 5.996, 5.364, 0.218)
    g.box(spruce, 0, 0, 3.209, 6.019, 5.399, 0.176)
    g.frustum(roof, 0, 0, 3.28, 4.406, 6.12, 5.477, 2.106, 0.114)
    g.rod(gold, (-1.091, 0, 4.384), (1.091, 0, 4.384), 0.063)
    for x in [-1, 1]:
        for y in [-1, 1]:
            g.rod(navy, (x * 3.079, y * 2.748, 3.26), (x * 1.018, 0, 4.42), 0.067)
    g.face(spruce, -0.891, -2.325, 2.664, 2.971, 0.521, 0.163, 0.043)
    g.sign(ivory, "受 付    /    INFORMATION", -0.891, -2.411, 2.662, 2.517, 0.178)
    g.box(honey, 1.174, -1.946, 0.013, 1.341, 0.841, 0.129)
    r.place("Gatehouse   /   information window and zinc roof", g)
    r.place("Filing", lambda: cabinet(4.355, 0.657, 0.991, birch, 8), 0, 1.393, 0.0645)
    g = Detail()
    g.box(pecan, 0, 0.193, 0.665, 1.786, 0.027, 1.32)
    for x in (-0.917, 0.917):
        g.box(honey, x, 0, 0.66, 0.052, 0.421, 1.32)
    g.box(honey, 0, 0, 1.347, 1.9, 0.439, 0.056)
    for j in range(3):
        z = 0.12 + j * 0.395
        g.box(birch, 0, -0.013, z, 1.795, 0.396, 0.04)
        for i in range(4):
            x, k = (i - 1.5) * 0.433, (i + j) % 3
            h, cloth = 0.242 + 0.025 * k, (vellum, rose, spruce)[k]
            g.rounded(cloth, x, -0.009, z + 0.02 + h / 2, 0.397, 0.347, h, 0.016, 0.006)
            g.rounded(cloth, x, -0.009, z + 0.02 + h + 0.013, 0.412, 0.362, 0.028, 0.015, 0.005)
            g.face(gold, x, -0.188, z + 0.176, 0.198, 0.092, 0.016, 0.005)
            g.face(paper, x, -0.197, z + 0.176, 0.185, 0.076, 0.004, 0.003)
            g.sign(ink, f"F {i + j * 4 + 1:02}", x, -0.201, z + 0.176, 0.114, 0.038)
    r.place("Filing cases", g, 0.911, 1.55, 1.0555)
    r.place("Chairs", chair, -1.402, -0.083, 0.0645, -pi / 2, key="recital")
    # The cut feet have flat soles. Leave 0.05 mm between the lacquer
    # and the finished floor so the two full faces never coincide.
    r.place("Desk", trestle, -1.274, -1.052, 0.06455, key="trestle")
    r.place("Pass desk", lambda: terminal(1), -1.354, -1.104, 0.8355, pi, key="front-terminal")
    r.place("Information lamp", task_lamp, -1.984, -1.193, 0.8325, 0, key="desk-light")
    r.place("Found property", lambda: paper_set(1), -1.018, -1.925, 1.0945, key=("papers", 1)).scale = (
        0.813,
    ) * 3
    # The brass bell sits in the clear part of the pass-through. A set of
    # numbered tags and hooks occupies the empty half of the back wall.
    g = Detail()
    g.turn(pecan, 0, 0, [(0, 0.082), (0.013, 0.085), (0.021, 0.077), (0.029, 0.072)], 24)
    g.turn(
        gold,
        0,
        0,
        [(0.026, 0.078), (0.034, 0.081), (0.052, 0.075), (0.071, 0.061), (0.09, 0.034), (0.094, 0.009)],
        32,
    )
    g.turn(iron, 0, 0, [(0.092, 0.008), (0.113, 0.007), (0.116, 0.017), (0.123, 0.015)], 16)
    g.rounded(spruce, 0.206, 0, 0.011, 0.198, 0.128, 0.022, 0.017, 0.004)
    g.turn(zinc, 0.228, 0, [(0.019, 0.044), (0.031, 0.041), (0.056, 0.026), (0.07, 0.014)], 16)
    g.rod(navy, (0.228, 0, 0.039), (0.247, 0.037, 0.223), 0.008, 9)
    g.rod(gold, (0.243, 0.029, 0.191), (0.248, 0.038, 0.229), 0.009, 9)
    g.pipe(
        iron,
        [
            (0.248, 0.038, 0.229),
            (0.307, 0.051, 0.173),
            (0.337, 0.073, 0.021),
            (0.246, 0.084, 0.009),
            (0.141, 0.067, 0.022),
        ],
        0.0024,
        5,
    )
    r.place("Bell and visitor pen", g, -0.779, -2.155, 1.0945)
    g = Detail()
    g.face(pecan, 0, 0, 0, 1.994, 1.21, 0.099, 0.046)
    g.face(birch, 0, -0.052, 0, 1.906, 1.117, 0.029, 0.042)
    g.face(spruce, 0, -0.071, 0.399, 1.832, 0.213, 0.02, 0.022)
    g.sign(ivory, "来 校 者 証    /    VISITOR PASSES", 0, -0.084, 0.396, 1.406, 0.102)
    for j in range(2):
        for i in range(6):
            x, z = (i - 2.5) * 0.284, 0.208 - 0.371 * j
            g.rod(gold, (x, -0.062, z), (x, -0.139, z), 0.011, 8)
            g.ell(gold, x, -0.139, z, 0.016, 0.014, 0.016, 9)
            if (i, j) in ((1, 0), (3, 1)):
                continue
            g.pipe(
                iron,
                [
                    (x - 0.067, -0.118, z - 0.116),
                    (x - 0.019, -0.112, z + 0.002),
                    (x + 0.018, -0.112, z + 0.002),
                    (x + 0.068, -0.118, z - 0.116),
                ],
                0.006,
                6,
            )
            g.face(navy if not j else spruce, x, -0.121, z - 0.175, 0.213, 0.154, 0.023, 0.017)
            g.face(paper, x, -0.134, z - 0.179, 0.194, 0.111, 0.004, 0.008)
            g.sign(ink, f"V {i + 6 * j + 1:02}", x, -0.138, z - 0.176, 0.147, 0.064)
    r.place("Badges   /   pegboard and pass numbers", g, -1.144, 1.789, 1.797)
    r.light(0, 0, 2.956, 126, night=83)
    r.place("Fern", planter, 2.38, -2.794, -0.077, key="fern")
    r.place("Fern", planter, -2.38, -2.794, -0.077, key="fern")
    # The middle guide straddles the paving edge. Cast a levelling
    # block on each actual support and reuse all three sign assemblies.
    g = Detail()
    for name, x, y, z, angle, support in [
        ("student guide", -14.113, 8.616, 0.036, 0.696, (-20.314, -20.314)),
        ("campus", 21.292, 24.339, 0.019, -0.971, (None, 16.23)),
        ("stands", 71.899, 181.133, 0.027, 0.728, (None, None)),
    ]:
        visitors.place("Directory   /   " + name, lambda: map_panel(outdoor=True), x, y, z, angle, key="campus-map")
        for span, edge in zip((-1.282, 1.282), support):
            base = walk_height(edge) if edge is not None else 0
            top = z + 0.019
            g.box(paving, x + span * cos(angle), y + span * sin(angle), (top + base) / 2,
                  0.229, 0.28, top - base, angle)
    visitors.place("Timetable bench", bench, 18.561, 15.294, 0.024, -pi / 2, key="cedar-bench")
    DISTRICT_VIEWS.extend(
        [
            r.view("gatehouse", "Visitor reception", (-4.64, -7.284, 1.574), (0.422, -1.621, 1.781), 25),
            visitors.view("guide", "Campus directory", (18.317, 22.487, 1.656), (21.292, 24.339, 1.667), 28),
        ]
    )
    for x1, x2, y1, y2 in [
        (13.328, 24.88, 8.7, 16.481),
        (-20.314, -12.685, 7.688, 12.031),
        (-23.445, -17.321, 20.312, 24.916),
        (16.23, 25.19, 20.103, 24.695),
        (-59.21, -26.79, 7.011, 16.52),
        (26.921, 59.739, 7.105, 16.52),
    ]:
        g.slab(tile, x1, x2, y1, y2, -0.017, walk_height(x1))
    for s in [-1, 1]:
        g.slab(paving, 15.18 * s, 18.961 * s, 18.136, 43.731, -0.018, 0.031)
        g.slab(tile, 15.163 * s, 18.36 * s, 43.7, 56.261, -0.018, 0.036)
        for y in (18, 33.3, 43.43):
            g.slab(tile, s * 16.663, s * 26.01, y - 1.233, y + 1.233, -0.024, 0.037)
        g.slab(asphalt, 35.931 * s, 51.416 * s, 34.87, 41.82, -0.018, 0.037)
        rack(visitors, 44.31 * s, 10.914, pi)
        rack(visitors, 43.756 * s, 37.619, pi)
        visitors.place("Street   /   recycling", bin_pair, 52.191 * s, 11.049, 0.028, pi, key="street-bins")
    visitors.place("Visitor walks and cycling courts", g)
    DISTRICT_VIEWS.extend(
        [
            visitors.view(
                "bicycle", "The morning commute", (-51.439, 12.809, 0.849), (-48.373, 10.906, 0.716), 38
            ),
            visitors.view(
                "cycle-shed", "Covered bicycle stands", (33.283, 16.869, 1.516), (43.141, 11.014, 1.527), 25
            ),
        ]
    )


crossing()
lodge()
close()
