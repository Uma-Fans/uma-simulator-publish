"""Chessmen, clock, benches and playing terrace."""

from math import cos, pi, sin, tau

from craft import Mesh, bronze, gold, iron, ivory, navy, oak, paving, shade, teak, trim
from garden_walks.site import (
    E,
    Y,
    basalt,
    bone,
    cypress,
    flowers,
    game,
    jasper,
    label,
    lacquer,
    marl,
    pine,
    post,
    put,
    rng,
    rotate,
)
from mathutils import Vector


def chesspiece(g, piece, white):
    # Heights are scaled up for the lawn. Each profile keeps a broad plinth
    # and a visibly undercut collar, like a turned boxwood set.
    m = bone if white else lacquer
    rim = gold if white else bronze
    e = trim if white else iron
    size = {"P": 0.73, "K": 1.09, "Q": 1.01, "B": 0.91, "R": 0.934, "N": 0.922}[piece]
    z = 0.24 + (0.25 if piece in "RKQ" else 0.205 if piece == "B" else 0.127 if piece == "P" else 0.088)
    g.turn(
        m,
        0,
        0,
        [
            (0, 0.193),
            (0.012, 0.214),
            (0.043, 0.222),
            (0.061, 0.217),
            (0.076, 0.198),
            (0.081, 0.207),
            (0.097, 0.203),
            (0.115, 0.169),
            (0.126, 0.164),
            (0.146, 0.156),
            (0.153, 0.146),
            (0.173, 0.139),
            (0.187, 0.111),
            (0.239, 0.092),
            (z - 0.08, 0.074),
            (z - 0.04, 0.078),
            (z - 0.012, 0.096),
            (z, 0.142),
            (z + 0.024, 0.144),
            (z + 0.038, 0.111),
            (z + 0.061, 0.093),
        ],
        22,
    )
    g.turn(rim, 0, 0, [(0.067, 0.211), (0.074, 0.212)], 22)
    g.turn(rim, 0, 0, [(z + 0.02, 0.148), (z + 0.031, 0.144)], 22)
    top = z + 0.061
    if piece == "P":
        g.ell(m, 0, 0, top + 0.071, 0.103, 0.103, 0.108, 16)
        g.turn(m, 0, 0, [(z + 0.042, 0.083), (z + 0.074, 0.099)], 18)
    if piece == "R":
        g.turn(
            m,
            0,
            0,
            [
                (top - 0.031, 0.144),
                (top + 0.058, 0.164),
                (top + 0.103, 0.163),
                (top + 0.099, 0.135),
                (top + 0.077, 0.122),
            ],
            22,
        )
        for j in range(7):
            a = j * tau / 7
            g.box(m, 0.137 * cos(a), 0.137 * sin(a), top + 0.129, 0.053, 0.08, 0.069, a)
    if piece == "K":
        g.turn(
            m,
            0,
            0,
            [
                (top - 0.031, 0.087),
                (top + 0.025, 0.123),
                (top + 0.104, 0.152),
                (top + 0.131, 0.146),
                (top + 0.149, 0.084),
                (top + 0.17, 0.062),
                (top + 0.187, 0.077),
            ],
            22,
        )
        g.turn(rim, 0, 0, [(top + 0.091, 0.151), (top + 0.108, 0.154)], 22)
        g.box(m, 0, 0, top + 0.261, 0.055, 0.057, 0.186)
        g.box(m, 0, 0, top + 0.281, 0.154, 0.056, 0.052)
        g.ell(rim, 0, -0.031, top + 0.282, 0.017, 0.009, 0.018, 10)
    if piece == "Q":
        g.turn(
            m,
            0,
            0,
            [
                (top - 0.02, 0.076),
                (top + 0.032, 0.101),
                (top + 0.149, 0.144),
                (top + 0.151, 0.119),
                (top + 0.126, 0.108),
            ],
            22,
        )
        for j in range(10):
            a = tau * j / 10
            x, y = 0.143 * cos(a), 0.143 * sin(a)
            g.rod(m, (x * 0.78, y * 0.78, top + 0.042), (x, y, top + 0.191), 0.031, 8, 0.022)
            g.ell(rim, x, y, top + 0.192, 0.026, 0.026, 0.026, 8)
        g.ell(m, 0, 0, top + 0.166, 0.099, 0.099, 0.089, 14)
        g.ell(m, 0, 0, top + 0.269, 0.049, 0.049, 0.046, 11)
    if piece == "B":
        g.turn(
            m,
            0,
            0,
            [
                (top - 0.032, 0.071),
                (top + 0.031, 0.09),
                (top + 0.091, 0.116),
                (top + 0.142, 0.109),
                (top + 0.19, 0.078),
                (top + 0.25, 0.019),
            ],
            22,
        )
        g.ell(m, 0, 0, top + 0.269, 0.042, 0.042, 0.044, 12)
        for s in (-1, 1):
            g.rod(e, (-0.068, s * 0.056, top + 0.199), (0.049, s * 0.097, top + 0.08), 0.013, 9)
    if piece == "N":
        g.turn(m, 0, 0, [(top - 0.014, 0.134), (top + 0.018, 0.128), (top + 0.044, 0.098)], 20)
        g.polygon(
            m,
            [
                (-0.135, top + 0.016),
                (0.11, top + 0.016),
                (0.027, top + 0.176),
                (0.058, top + 0.226),
                (0.164, top + 0.175),
                (0.203, top + 0.23),
                (0.142, top + 0.289),
                (0.055, top + 0.419),
                (0.006, top + 0.384),
                (-0.066, top + 0.357),
                (-0.133, top + 0.26),
                (-0.17, top + 0.091),
            ],
            0,
            0.096,
        )
        for j in range(8):
            a = 0.13 + j * 0.175
            g.ell(m, -0.023 - 0.126 * cos(a), 0, top + 0.085 + 0.25 * sin(a), 0.051, 0.074, 0.059, 10)
        for s in (-1, 1):
            g.ell(m, 0.029, 0.031 * s, top + 0.311, 0.091, 0.047, 0.085, 11)
            g.ell(e, 0.066, s * 0.075, top + 0.333, 0.015, 0.01, 0.016, 9)
            g.rod(m, (0.006, s * 0.042, top + 0.358), (-0.008, s * 0.069, top + 0.464), 0.033, 8, 0.005)
            g.ell(e, 0.164, s * 0.048, top + 0.238, 0.012, 0.007, 0.009, 8)
            g.rod(rim, (0.108, 0.055 * s, top + 0.289), (0.139, 0.053 * s, top + 0.201), 0.009, 7)
            g.rod(rim, (0.129, 0.055 * s, top + 0.235), (-0.046, 0.071 * s, top + 0.092), 0.005, 6)
    g.v[:] = [Vector(p) * size for p in g.v]


def piece_at(x, y, piece, white, i):
    n = {"P": "Pawn", "R": "Rook", "K": "King", "Q": "Queen", "B": "Bishop", "N": "Knight"}[piece]
    name = ("Boxwood" if white else "Ebony") + "   /   " + n
    put(
        game,
        ("chess", piece, white),
        name,
        (x, y, 0.149),
        lambda g: chesspiece(g, piece, white),
        (pi if not white else 0) + 0.083 * sin(i) if piece == "N" else rng.uniform(-0.17, 0.17),
        bevel=0.003 if piece == "N" else 0,
    )


def bench(g):
    for side in (-1, 1):
        x = side * 0.808
        g.rod(pine, (x, -0.316, 0.055), (x, 0.202, 0.567), 0.045, 8)
        g.rod(pine, (x, 0.279, 0.055), (x, -0.203, 0.473), 0.045, 8)
        g.rod(pine, (x, 0.135, 0.421), (x, 0.379, 1.017), 0.037, 8)
        g.box(pine, x, 0.018, 0.424, 0.078, 0.588, 0.064)
        for y in (-0.31, 0.28):
            g.box(iron, x, y, 0.052, 0.117, 0.128, 0.046)
        g.arch(pine, x, 0, 0.457, 0.231, 0.218, 0.037, 0.046, 14)
        rotate(g, len(g.v) - 60, (x, 0, 0.457), (0, 0, pi / 2))
        g.box(oak, x, 0, 0.71, 0.094, 0.394, 0.04)
        g.ell(gold, x + side * 0.041, 0.011, 0.342, 0.018, 0.022, 0.021, 8)
    for j in range(6):
        g.box(oak, 0, (j - 2.5) * 0.089, 0.493, 1.951, 0.079, 0.072)
    for j in range(4):
        y = 0.185 + 0.039 * j
        z = 0.633 + j * 0.103
        g.box(cypress, 0, y, z, 1.951, 0.049, 0.09)
        for s in (-1, 1):
            g.rod(iron, (s * 0.808, y - 0.021, z), (s * 0.808, y - 0.029, z), 0.009, 8)
    g.rod(pine, (-0.835, 0.04, 0.28), (0.835, 0.04, 0.28), 0.027)


def clock(g):
    g.box(teak, 0, 0, 0.038, 0.774, 0.31, 0.076)
    g.box(teak, 0, 0.024, 0.222, 0.741, 0.196, 0.348)
    g.box(oak, 0, -0.078, 0.222, 0.696, 0.026, 0.312)
    for s in (-1, 1):
        x = s * 0.173
        g.rod(bronze, (x, -0.087, 0.224), (x, -0.101, 0.224), 0.139, 32)
        g.rod(ivory, (x, -0.099, 0.224), (x, -0.104, 0.224), 0.127, 32)
        for i in range(60):
            a = i * tau / 60
            g.rod(
                iron,
                (x + 0.12 * sin(a), -0.105, 0.224 + 0.12 * cos(a)),
                (
                    x + (0.098 if i % 5 == 0 else 0.111) * sin(a),
                    -0.105,
                    0.224 + (0.098 if i % 5 == 0 else 0.111) * cos(a),
                ),
                0.0022 if i % 5 else 0.0035,
                5,
            )
        for i, a in enumerate((1.36 * s, 2.565 * s)):
            g.rod(
                iron,
                (x, -0.107 - i * 0.003, 0.224),
                (x + (0.09 - i * 0.029) * sin(a), -0.107 - i * 0.003, 0.224 + (0.09 - i * 0.029) * cos(a)),
                0.005,
                6,
            )
        g.rod(bronze, (x, -0.11, 0.224), (x, -0.119, 0.224), 0.011, 10)
        g.rod(iron, (x, 0.015, 0.391), (x, 0.015, 0.461 + s * 0.018), 0.013, 9)
        g.turn(
            bronze,
            x,
            0.015,
            [(0.448 + s * 0.018, 0.057), (0.469 + s * 0.018, 0.057), (0.475 + s * 0.018, 0.044)],
            16,
        )
    g.box(bronze, 0, -0.101, 0.128, 0.035, 0.038, 0.043)


def plaza(coll, name, x, y, r, z):
    g = Mesh()
    g.turn(paving, 0, 0, [(0.011, r), (z, r)], 96, smooth=False)
    for rr, w, m in [
        (r - 0.042, 0.171, shade),
        (r - 0.232, 0.053, marl),
        (r - 0.48, 0.077, shade),
        (r - 0.57, 0.051, marl),
    ]:
        for j in range(88):
            a = tau * j / 88
            g.box(m, rr * cos(a), rr * sin(a), z + 0.003, w, tau * rr / 88 - 0.009, 0.019, a)
    g.finish(name, coll, (x, y, 0))


def game_court():
    plaza(game, "Roundel   /   chess terrace", E, Y, 9.46, 0.091)
    g = Mesh()
    g.box(marl, 0, 0, 0.104, 7.112, 7.112, 0.043)
    # Position after 1.d4 d5 2.c4 e6 3.Nc3 Nf6 4.Bg5 Be7.
    moves = {"d2": "d4", "d7": "d5", "c2": "c4", "e7": "e6", "b1": "c3", "g8": "f6", "c1": "g5", "f8": "e7"}
    for i in range(8):
        for j in range(8):
            g.box(
                ivory if (i + j) % 2 else marl, (i - 3.5) * 0.8, (j - 3.5) * 0.8, 0.133, 0.794, 0.794, 0.032
            )
        for s in (-1, 1):
            for k in (0, 1):
                a = (i - 3.5) * 0.8
                x, y = (a, s * 3.364) if k == 0 else (s * 3.364, a)
                label(
                    game,
                    "ABCDEFGH"[i] if k == 0 else str(i + 1),
                    (E + x, Y + y, 0.131),
                    0.178,
                    bone,
                    (0, 0, 0),
                )
        for j in [0, 1, 6, 7]:
            square = "abcdefgh"[i] + str(j + 1)
            target = moves.get(square, square)
            x = E + ("abcdefgh".index(target[0]) - 3.5) * 0.8
            y = Y + (float(target[1]) - 4.5) * 0.8
            piece = "RNBQKBNR"[i] if j in (0, 7) else "P"
            piece_at(x, y, piece, j < 2, i + j)
    g.finish("Sixty-four marble squares", game, (E, Y, 0), bevel=0.007)
    for i in range(12):
        if i % 6 == 0:
            continue
        a = tau * i / 12
        put(
            game,
            "seat",
            "Park bench   /   cast frame and oiled slats",
            (E + 7.59 * cos(a), Y + 7.59 * sin(a), 0.062),
            bench,
            a - pi / 2,
            bevel=0.005,
        )
    g = Mesh()
    x, y = 4.902, 0.28
    g.turn(
        basalt,
        x,
        y,
        [(0.081, 0.381), (0.202, 0.381), (0.229, 0.321), (0.288, 0.257), (0.739, 0.198), (0.843, 0.29)],
        8,
        smooth=False,
    )
    g.box(teak, x, y, 0.876, 1.469, 0.76, 0.104)
    g.box(gold, x, y, 0.923, 1.478, 0.77, 0.009)
    g.box(oak, x, y, 0.956, 1.49, 0.779, 0.059)
    g.box(ivory, x + 0.421, y - 0.056, 0.993, 0.386, 0.51, 0.024)
    g.box(marl, x + 0.42, y + 0.174, 1.007, 0.31, 0.034, 0.007)
    # A sprung clip holds the scorecard. The grooves run across both columns.
    g.box(iron, x + 0.42, y + 0.199, 1.009, 0.155, 0.041, 0.012)
    g.rod(bronze, (x + 0.353, y + 0.196, 1.017), (x + 0.487, y + 0.196, 1.017), 0.007, 12)
    for u in [-0.061, 0.061]:
        g.rod(iron, (x + 0.42 + u, y + 0.196, 1.021), (x + 0.42 + 0.44 * u, y + 0.254, 1.043), 0.0038, 7)
    g.rod(iron, (x + 0.393, y + 0.254, 1.043), (x + 0.447, y + 0.254, 1.043), 0.0038, 7)
    for u in [0.252, 0.417, 0.582]:
        g.box(navy, x + u, y - 0.064, 1.006, 0.002, 0.405, 0.0016)
    for i in range(13):
        g.box(navy, x + 0.416, y + 0.12 - i * 0.031, 1.008, 0.341, 0.003, 0.002)
    for i in range(4):
        for j in range(2):
            g.box(navy, x + 0.338 + j * 0.148, y + 0.134 - i * 0.031, 1.009, 0.065 + i * 0.004, 0.008, 0.002)
    g.rod(jasper, (x + 0.641, y - 0.26, 0.998), (x + 0.661, y + 0.014, 0.998), 0.012, 7)
    g.rod(teak, (x + 0.641, y - 0.26, 0.998), (x + 0.638, y - 0.292, 0.998), 0.012, 7, 0.002)
    rotate(g, 0, (x, y, 0), (0, 0, -pi / 2))
    g.finish("Score sheet   /   clock table", game, (E, Y, 0), bevel=0.002)
    put(game, "clock", "Two-dial match clock", (E + x + 0.05, Y + y + 0.267, 0.984), clock, -pi / 2)
    for i in range(54):
        a = tau * i / 54
        if abs(sin(a)) > 0.251:
            flowers(E + 10.55 * cos(a), Y + 10.55 * sin(a), 0, i, 1.14)
    for i in [1, 8, 10, 17, 19, 26, 28, 35]:
        a = tau * i / 36
        if abs(sin(a)) < 0.25:
            continue
        put(game, "light", "Louvred promenade lamp", (E + 8.42 * cos(a), Y + 8.42 * sin(a), 0.085), post)
