"""Council desk joinery, chairs and tables."""

from math import cos, exp, pi, sin, tau

from craft import Mesh, bronze, gold, iron, oak, teak
from east_return.council import bouquet
from east_return.fittings import (
    attach,
    baize,
    carve,
    cord,
    council,
    cup,
    figured,
    frame,
    hide,
    maple,
    pad,
    pen,
    piping,
    report,
    stile,
)
from teaching.rooms import paper


def leg(g, x, y, top, base=0):
    """Turned and tapered leg with a pair of brass ferrules."""

    def profile(data):
        return [(base + t * (top - base), r) for t, r in data]

    g.turn(
        stile,
        x,
        y,
        profile(
            [
                (0, 0.023),
                (0.049, 0.027),
                (0.094, 0.024),
                (0.157, 0.023),
                (0.571, 0.034),
                (0.636, 0.028),
                (0.687, 0.041),
                (0.725, 0.044),
                (0.787, 0.039),
                (0.842, 0.031),
                (0.91, 0.034),
                (1, 0.029),
            ]
        ),
        16,
    )
    for t, r in [(0.08, 0.027), (0.61, 0.037), (0.865, 0.035)]:
        g.turn(bronze, x, y, profile([(t - 0.016, r - 0.003), (t, r), (t + 0.02, r), (t + 0.031, r - 0.003)]), 16)


def secretary_chair():
    g = Mesh()
    for s in (-1, 1):
        for t in (-1, 1):
            # Front pair rests on the rug. Rear pair lands on maple.
            leg(g, 0.301 * s, 3.157 + t * 0.256, 0.476, 0.0325 if t < 0 else 0.0155)
        g.box(stile, s * 0.296, 3.159, 0.426, 0.049, 0.554, 0.118)
        g.box(figured, 0, 3.157 + s * 0.247, 0.428, 0.627, 0.051, 0.088)
        g.turn(
            stile,
            s * 0.34,
            2.987,
            [(0.422, 0.032), (0.507, 0.039), (0.553, 0.026), (0.701, 0.023), (0.758, 0.036)],
        )
        piping(
            g,
            figured,
            [
                (s * 0.341, 2.927, 0.732),
                (s * 0.341, 2.939, 0.769),
                (s * 0.341, 3.196, 0.777),
                (s * 0.343, 3.32, 0.859),
                (s * 0.345, 3.34, 1.041),
            ],
            0.033,
            10,
        )
        pad(g, baize, (s * 0.341, 3.082, 0.783), (0.089, 0.311, 0.054), cord)
    pad(g, baize, (0, 3.151, 0.502), (0.649, 0.545, 0.129), cord)
    # An arched crest rail, a bowed backrest and individual brass nailheads.
    pts = []
    for i in range(49):
        u = (i - 24) / 24
        pts.append((u * 0.371, 3.414 - 0.085 * u * u, 1.491 - 0.105 * u**2 + 0.035 * exp(-u * u * 32)))
    piping(g, stile, pts, 0.039, 12)
    back = []
    for j in range(25):
        v = j / 24
        for i in range(49):
            u = (i - 24) / 24
            z = 0.477 + v * (pts[i][2] - 0.502)
            x = u * (0.36 - 0.048 * sin(pi * v) ** 2)
            y = pts[i][1] - 0.023 - 0.076 * (1 - u * u) * sin(pi * v) - 0.066 * sin(1.8 * pi * v) ** 2
            back.append((x, y, z))
    faces = [(j, j + 1, j + 50, j + 49) for j in range(49 * 24) if j % 49 < 48]
    g.add(baize, back, faces, True)
    rear = [(x, y + 0.072, z) for x, y, z in back]
    g.add(stile, rear, [face[::-1] for face in faces], True)
    edge = back[::49] + back[-48:] + back[-50::-49]
    piping(g, stile, edge, 0.036, 10)
    piping(g, cord, [(x * 0.944, y - 0.027, z - 0.018) for x, y, z in edge], 0.005)
    for i, (x, y, z) in enumerate(edge):
        if i % 2:
            g.ell(bronze, x * 0.938, y - 0.031, z - 0.021, 0.008, 0.007, 0.008, 7)
    for i in range(7):
        a = pi * i / 6
        x = 0.034 * cos(a)
        g.ell(bronze, x, 3.363, 1.517 + 0.026 * sin(a), 0.006, 0.006, 0.013, 6)
    attach(g, council, 'Council   /   president’s arched chair', r=0)


def carving(g, x, y, z, r):
    g.arch(bronze, x, y, z, r * 0.90, r * 0.90, 0.004, 0.007, 48, 0, tau)
    g.ell(carve, x, y, z, 0.22 * r, 0.008, 0.22 * r, 10)
    for i in range(8):
        a = tau * i / 8
        curve = []
        for j in range(17):
            t = tau * j / 16
            u, v = r * (0.51 + 0.272 * cos(t)), r * 0.116 * sin(t)
            curve.append((x + u * cos(a) - v * sin(a), y, z + u * sin(a) + v * cos(a)))
        piping(g, bronze, curve, 0.0038)
    g.arch(gold, x, y - 0.006, z, r * 0.107, r * 0.107, 0.003, 0.003, 20, 0, tau)


def president_desk():
    # Separate drawer pedestals leave a knee recess on the working side.
    g = Mesh()
    g.box(figured, 0, 1.812, 0.415, 2.311, 0.124, 0.598)
    g.box(figured, 0, 2.237, 0.729, 2.448, 0.987, 0.163)
    for x in (-0.884, 0.884):
        g.box(stile, x, 2.253, 0.39, 0.682, 0.999, 0.642)
        for side in (-1, 1):
            g.box(stile, x + side * 0.259, 1.729, 0.386, 0.087, 0.093, 0.566)
        for t in (-1, 1):
            for y in (1.856, 2.645):
                g.turn(
                    stile,
                    x + t * 0.228,
                    y,
                    [(0.036, 0.043), (0.045, 0.056), (0.084, 0.073), (0.117, 0.061), (0.13, 0.054)],
                )
        for z, w, d in [(0.107, 0.674, 0.988), (0.13, 0.744, 1.039), (0.157, 0.698, 1.008), (0.63, 0.692, 1.013)]:
            g.box(figured, x, 2.25, z, w, d, 0.038)
        for j in range(3):
            z = 0.248 + j * 0.15
            g.box(figured, x, 2.762, z, 0.57, 0.034, 0.14)
            g.box(carve, x, 2.779, z, 0.526, 0.013, 0.101)
            g.rod(bronze, (x, 2.778, z), (x, 2.823, z), 0.011, 12)
            g.ell(gold, x, 2.823, z, 0.021, 0.014, 0.021, 10)
    for z, w, d, h, m in [
        (0.654, 2.524, 1.071, 0.041, carve),
        (0.679, 2.539, 1.086, 0.013, bronze),
        (0.742, 2.529, 1.067, 0.114, stile),
        (0.797, 2.572, 1.092, 0.029, carve),
        (0.821, 2.639, 1.134, 0.024, frame),
        (0.848, 2.662, 1.148, 0.034, figured),
    ]:
        g.box(m, 0, 2.243, z, w, d, h)
    g.box(stile, 0, 1.726, 0.405, 1.173, 0.054, 0.419)
    attach(g, council, 'Council   /   pedestal desk with carved edge', r=0.006)
    g = Mesh()
    for x in (-0.884, 0.884):
        for side in (-1, 1):
            xc = x + 0.259 * side
            for q in (-1, 0, 1):
                g.rod(figured, (xc + 0.023 * q, 1.682, 0.207), (xc + 0.023 * q, 1.682, 0.573), 0.007, 8)
            for z in (0.186, 0.589):
                g.box(bronze, xc, 1.681, z, 0.089, 0.018, 0.013)
        g.box(figured, x, 1.741, 0.386, 0.421, 0.051, 0.411)
        for s in (-1, 1):
            g.box(carve, x + 0.211 * s, 1.69, 0.386, 0.022, 0.048, 0.426)
            g.box(carve, x, 1.69, 0.386 + s * 0.207, 0.433, 0.048, 0.021)
        carving(g, x, 1.711, 0.396, 0.082)
    for s in (-1, 1):
        g.box(carve, s * 0.529, 1.691, 0.406, 0.034, 0.041, 0.436)
        g.box(carve, 0, 1.691, 0.406 + 0.21 * s, 1.068, 0.041, 0.033)
        g.box(bronze, 0, 1.667, 0.406 + 0.19 * s, 1.034, 0.007, 0.004)
        g.box(bronze, 0, 1.691, 0.732 + s * 0.041, 2.329, 0.041, 0.006)
        for q in (-1, 1):
            curl = []
            for i in range(38):
                t = i / 37
                a = t * tau + 0.81
                r = 0.087 * (1 - t * 0.86)
                curl.append((s * (0.286 + 0.108 * t + r * cos(a)), 1.69, 0.406 + q * (0.04 + r * sin(a))))
            piping(g, carve, curl, 0.007)
    carving(g, 0, 1.69, 0.406, 0.16)
    attach(g, council, 'Council   /   fluting and gilt rosettes', r=0.0017)
    g = Mesh()
    # A leather blotter, bound minute books, inkstand, pen and pearl teacup.
    g.box(hide, 0, 2.378, 0.869, 1.269, 0.649, 0.009)
    for s in (-1, 1):
        g.box(gold, 0, 2.378 + 0.306 * s, 0.874, 1.226, 0.002, 0.001)
        g.box(gold, 0.612 * s, 2.378, 0.874, 0.002, 0.613, 0.001)
    report(g, 0, 2.45, 0.874)
    for j, c in enumerate([frame, hide, baize]):
        x = 0.939 - 0.023 * j
        z = 0.866 + j * 0.061
        g.box(paper, x, 2.117, z + 0.029, 0.29, 0.366, 0.046)
        g.box(c, x - 0.152, 2.117, z + 0.031, 0.024, 0.392, 0.059)
        for off in (0.004, 0.056):
            g.box(c, x, 2.117, z + off, 0.32, 0.39, 0.008)
        for y in (1.958, 2.263):
            g.box(gold, x - 0.157, y, z + 0.029, 0.023, 0.006, 0.056)
        g.box(gold, x, 1.928, z + 0.03, 0.126, 0.006, 0.022)
    g.box(figured, -0.364, 2.173, 0.898, 0.317, 0.136, 0.046)
    g.turn(iron, -0.439, 2.164, [(0.919, 0.043), (0.943, 0.046), (0.987, 0.033), (1.002, 0.026)], 8, smooth=False)
    g.turn(gold, -0.439, 2.164, [(0.988, 0.033), (1.009, 0.033), (1.013, 0.024)])
    g.rod(gold, (-0.304, 2.164, 0.918), (-0.289, 2.193, 0.991), 0.017, 12, 0.01)
    g.rod(pen, (-0.29, 2.193, 0.971), (-0.265, 2.239, 1.101), 0.007, 12)
    cup(g, -0.796, 2.472, 0.866)
    attach(g, council, 'Council   /   minute books, pen stand and leather blotter', r=0.001)


def council_tables():
    secretary_chair()
    president_desk()
    g = Mesh()
    g.box(maple, 0, 0, 0.491, 0.971, 1.918, 0.061)
    g.box(oak, 0, 0, 0.462, 0.943, 1.889, 0.016)
    for s in (-1, 1):
        g.box(oak, 0, s * 0.86, 0.421, 0.805, 0.041, 0.074)
        g.box(oak, s * 0.398, 0, 0.421, 0.041, 1.734, 0.074)
        for t in (-1, 1):
            leg(g, 0.399 * s, 0.864 * t, 0.455, -0.0035)
            g.box(maple, 0.399 * s, 0.864 * t, 0.422, 0.069, 0.069, 0.083)
    attach(g, council, 'Council   /   maple tea table with turned legs', 0, -0.42, 0.036, r=0.006)
    g = Mesh()
    for s in (-1, 1):
        g.box(teak, 0.439 * s, 0, 0.522, 0.002, 1.818, 0.001)
        g.box(teak, 0, 0.909 * s, 0.522, 0.882, 0.002, 0.001)
        cup(g, 0.277 * s, -0.531 * s, 0.523)
    attach(g, council, 'Council   /   gold rim tea service and inlay', 0, -0.42, 0.036, r=0)
    bouquet(0, -0.42, 0.559)
