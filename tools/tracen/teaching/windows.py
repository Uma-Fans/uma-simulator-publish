"""Arched classroom windows, pleated pairs of curtains, transverse beams and panelling."""

from math import cos, pi, sin

from craft import ivory, lime, mat, teak, trim
from joinery import Form, brass, upright, veneer
from teaching.classwork import place

oak_sill = veneer("Class • quarter-sawn oak sill", 0, ("4b301b", "936339", "c38753"))
cotton = mat(
    "Class • sky voile", "dceafb", 0.79, grain=246, other="f0f6fb", bump=0.00037
)
cotton.node_tree.nodes.get("Principled BSDF").inputs[
    "Sheen Weight"
].default_value = 0.46
border = mat("Class • bound hem", "cedbe9", 0.78)
panel = mat("Class • shadow line", "422916", 0.64)


def drape(sign, seed):
    g = Form()
    nx, ny = 40, 27

    def fabric(u, v):
        h = 0.362 + 0.015 * sin(seed * 0.44)
        wave = 2 * pi * (4.5 * u) + 0.332 * sin(6 * v + seed)
        w = 0.116 + 0.32 * abs(v - h) ** 1.43 + 0.232 * v**3 + 0.058 * (1 - v) ** 4
        x = sign * (
            0.777
            - u * w
            + 0.023 * sin(8 * v + 4 * seed) * (1 - v)
            + 0.011 * cos(5 * u + 3 * v)
        )
        y = (
            -0.01
            - (0.023 + 0.058 * abs(v - h)) * (sin(wave) + 0.18 * sin(2 * wave))
            - 0.067 * sin(pi * v) ** 2
            - 0.026 * (1 - v)
        )
        z = 0.956 + v * 2.773 + 0.023 * cos(wave + 0.48) * (1 - v) ** 4
        return x, y, z

    for i in range(2):
        grid = [fabric(j / nx, k / ny) for k in range(ny + 1) for j in range(nx + 1)]
        fs = [
            (q, q + 1, q + nx + 2, q + nx + 1)
            for k in range(ny)
            for j in range(nx)
            if (j in (0, nx - 1) or k in (0, ny - 1)) == bool(i)
            for q in [k * (nx + 1) + j]
        ]
        g.add(
            border if i else cotton,
            grid,
            [face if sign == -1 else face[::-1] for face in fs],
            True,
        )
    for t in [0.008, 0.982]:
        g.pipe(trim, [fabric(j / nx, t) for j in range(nx + 1)], 0.003, 6)
    for k in range(5):
        x, y, z = fabric((k + 0.5) / 5, 1)
        g.pipe(
            brass,
            [
                (x, -0.006 + 0.034 * sin(i * pi / 8), 3.761 + 0.035 * cos(i * pi / 8))
                for i in range(17)
            ],
            0.0045,
            6,
        )
    # Stitched band cinching the drape at the rosette.
    x, y, z = fabric(0.5, 0.362 + 0.015 * sin(seed * 0.44))

    def loop(t, z0):
        return (x + 0.102 * sin(t), y + 0.071 * cos(t), z + z0 + 0.026 * sign * sin(t))

    for v in [-0.046, 0.046]:
        g.pipe(trim, [loop(pi * i / 14, v) for i in range(29)], 0.004, 7)
    g.skin(
        border,
        [[loop(-pi * i / 14, v) for i in range(28)] for v in [-0.046, 0.046]],
        caps=False,
    )
    g.ell(brass, x, y - 0.071, z, 0.018, 0.009, 0.018, 10)
    return g


def bay():
    g = Form()
    # Heads, rails, the paired casement latches and sliding bolts.
    g.rod(oak_sill, (-2.69, -0.006, 3.762), (2.69, -0.006, 3.762), 0.021, 16)
    for off in [-2.68, 0, 2.68]:
        g.rod(brass, (off, -0.01, 3.762), (off, 0.274, 3.762), 0.019)
    for u in [-1.72, 0, 1.72]:
        for s in [-1, 1]:
            g.box(upright, u + s * 0.718, 0.18, 1.981, 0.084, 0.088, 2.181)
            g.box(upright, u + s * 0.022, 0.18, 1.981, 0.045, 0.088, 2.181)
            x = u + s * 0.059
            g.box(brass, x, 0.124, 1.647, 0.076, 0.022, 0.188)
            g.pipe(
                brass,
                [
                    (x, 0.135, 1.588),
                    (x, 0.081, 1.59),
                    (x, 0.072, 1.604),
                    (x, 0.072, 1.691),
                    (x, 0.081, 1.707),
                    (x, 0.135, 1.707),
                ],
                0.0095,
                9,
            )
        for i in range(4):
            g.box(
                oak_sill,
                u,
                0.171,
                0.92 + 0.714 * i,
                1.471,
                0.087,
                0.041 if i in [1, 2] else 0.081,
            )
    g.box(oak_sill, 0, 0.065, 3.86, 5.38, 0.28, 0.11)
    g.box(teak, 0, -0.061, 3.814, 5.41, 0.034, 0.019)
    g.box(oak_sill, 0, 0.128, 0.888, 5.574, 0.384, 0.069)
    g.box(teak, 0, -0.034, 0.832, 5.567, 0.075, 0.054)
    g.box(panel, 0, 0.155, 0.409, 5.539, 0.114, 0.813)
    for j in range(20):
        g.box(upright, (j - 9.5) * 0.276, 0.103, 0.435, 0.272, 0.061, 0.724)
    for h, d, t in [
        (0.064, 0.144, 0.127),
        (0.153, 0.119, 0.043),
        (0.764, 0.107, 0.074),
    ]:
        g.box(oak_sill, 0, 0.055, h, 5.587, d, t)
    return g


def beam():
    g = Form()

    # Segmental haunches at the spring of each beam, carried by the two piers.
    def arch(span, drop, crown, width, material):
        q = [
            (-span + drop * (1 - cos(t)), crown - drop * (1 - sin(t)))
            for t in [i * pi / 40 for i in range(21)]
        ]
        poly = (
            q
            + [(-y, z) for y, z in q[::-1]]
            + [
                (span, 4.289 if material == lime else 4.281),
                (-span, 4.289 if material == lime else 4.281),
            ]
        )
        start = len(g.v)
        g.polygon(material, poly, 0, width)
        g.transform(start, lambda a, b, c: (-b, a, c))

    arch(5.784, 0.776, 3.943, 0.423, ivory)
    arch(5.79, 0.836, 4.008, 0.461, lime)
    for s in [-1, 1]:
        g.box(lime, 0, 5.898 * s, 1.947, 0.462, 0.321, 3.894)
        for h, d, w, t, m in [
            (0.086, 0.411, 0.532, 0.172, oak_sill),
            (0.89, 0.397, 0.52, 0.077, oak_sill),
            (3.1, 0.383, 0.517, 0.091, ivory),
            (3.188, 0.41, 0.54, 0.065, lime),
        ]:
            g.box(m, 0, 5.898 * s, h, w, d, t)
        for z, u, d, h, m in [
            (4.041, 5.785, 0.112, 0.059, ivory),
            (4.121, 5.749, 0.109, 0.111, lime),
            (4.209, 5.701, 0.123, 0.073, ivory),
            (4.268, 5.64, 0.124, 0.051, lime),
        ]:
            g.box(m, 0, s * (u + 0.027), z, 11.787, d, h)
            g.box(m, s * u, 0, z, d, 11.828, h)
        for j in [-1, 1]:
            g.box(ivory, 5.721 * j, 5.869 * s, 1.971, 0.333, 0.394, 3.941)
            g.box(oak_sill, 5.721 * j, 5.869 * s, 0.067, 0.371, 0.431, 0.134)
    return g


def install(coll, x, y, z, variant):
    place("beam", beam, "Plaster  /  coved transverse beam", coll, (x, y, z))
    for side in [-1, 1]:
        u = x + side * 3
        place("window", bay, "Oak casements and wainscot", coll, (u, 133.35, z))
        for i in range(3):
            for s in [-1, 1]:
                seed = (i + side + s + variant) % 3
                place(
                    ("drape", s, seed),
                    lambda s=s, seed=seed: drape(s, seed),
                    "Voile  /  tied curtain",
                    coll,
                    (u + (i - 1) * 1.72, 133.35, z),
                )
