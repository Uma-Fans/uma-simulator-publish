"""Library joinery, bound collections and tables used across the teaching wings.

Coordinates are local to the foot of the furniture, with the front toward -Y.
Each chair, case, run of books and study arrangement is a separate linked mesh.
All lettering, bindings, page illustrations and surface patterns are procedural."""

from math import pi, sin
from random import Random

from craft import iron
from library_furniture.decor import (
    _archive,
    _brackets,
    _catalogue,
    _periodicals,
    _plant,
    _pouf,
    _stool,
    _trolley,
)
from library_furniture.joinery import (
    _board,
    _local,
    _place,
    _rect,
    _rings,
    _type,
    ash,
    maple,
    maple_end,
    maple_light,
    moss,
    oak,
    piping,
    walnut,
    walnut_end,
    walnut_leg,
)
from library_furniture.shelving import case
from library_furniture.writing import (
    _condiments,
    _letter,
    _stack,
    _study,
    _tray,
)

__all__ = ["_plant", "_stack", "_study", "_tray", "_type", "case", "decorate", "table"]


def _seat(g):
    # Splayed rear stiles are bent in steam from the shoe to the crest.
    for side in (-1, 1):
        for back in (-1, 1):
            path = [
                (0.006, 0.224, 0.211, 0.033),
                (0.018, 0.224, 0.211, 0.036),
                (0.366, 0.211, 0.19, 0.048),
                (0.425, 0.211, 0.19, 0.048),
            ]
            if back == 1:
                path.extend(
                    [(0.535, 0.211, 0.196, 0.046), (0.917, 0.217, 0.253, 0.044), (0.927, 0.217, 0.254, 0.039)]
                )
            _rings(
                g,
                walnut_leg,
                [[(a + side * x, b + back * y, z) for a, b in _rect(w, w, 0.004, 2)] for z, x, y, w in path],
            )
            g.turn(iron, side * 0.224, back * 0.211, [(0, 0.012), (0.003, 0.015), (0.007, 0.015)], 10)
            for z in [0.385, 0.404]:
                g.rod(oak, (side * 0.233, back * 0.19, z), (side * 0.236, back * 0.19, z), 0.005)
        _board(g, walnut_end, side * 0.213, 0, 0.393, 0.037, 0.356, 0.065, 0.005)
        _board(g, walnut_end, side * 0.218, 0, 0.176, 0.024, 0.401, 0.033, 0.003, 0.001)
        _board(g, walnut, 0, side * 0.19, 0.393, 0.384, 0.033, 0.065, 0.005)
        for h in (0.747, 0.872):
            y = 0.196 + (h - 0.535) * 0.15
            g.rod(oak, (side * 0.216, y + 0.021, h), (side * 0.216, y + 0.024, h), 0.005)
    _board(g, walnut, 0, 0, 0.18, 0.45, 0.028, 0.036, 0.005)
    _board(g, walnut, 0, -0.033, 0.431, 0.481, 0.398, 0.021, 0.036)

    # A rolled circular welt and a rounded top follow the edge of the seat.
    def seat_ring(z, t):
        return [(x, y - 0.039, z) for x, y in _rect(0.487 - 2 * t, 0.408 - 2 * t, 0.04 - t)]

    _rings(
        g,
        moss,
        [
            seat_ring(z, t)
            for z, t in [(0.441, 0.007), (0.448, 0), (0.47, 0), (0.48, 0.004), (0.487, 0.012), (0.489, 0.029)]
        ],
    )
    # The cord returns into the cushion. No internal discs across the seat.
    welt = [seat_ring(z, t) for z, t in [(0.455, 0), (0.457, -0.0018), (0.459, 0)]]
    _rings(g, piping, welt, caps=(False, False))

    # Curved back panel, bent around the sitter. Keep both faces continuous.
    def back(x, z, t):
        return (x, 0.253 + 0.15 * (z - 0.786) - 0.708 * x * x + t, z + 0.009 * (1 - (x / 0.21) ** 2))

    # Loft horizontally along the bow so even the top and bottom are curved.
    def bent(m, zc, w, h, d, r, cap):
        rings = []
        steps = 12
        div = 1 if m == piping else 2 if m == walnut else 3
        for i in range(steps + 1):
            x = (i / steps - 0.5) * w
            b = cap if i in (0, steps) else 0
            rings.append([back(x, z + zc, t) for t, z in _rect(d - 2 * b, h - 2 * b, r - b, div)])
        _rings(g, m, rings)

    bent(moss, 0.798, 0.403, 0.207, 0.053, 0.018, 0.007)
    bent(piping, 0.881, 0.393, 0.003, 0.056, 0.0013, 0.0004)
    bent(piping, 0.715, 0.393, 0.003, 0.056, 0.0013, 0.0004)
    bent(walnut, 0.911, 0.403, 0.023, 0.041, 0.005, 0.002)
    bent(walnut, 0.684, 0.403, 0.026, 0.041, 0.005, 0.002)


def _desk(g):
    # Solid end panels, shallow fielding and recessed adjustable plinths.
    for side in (-1, 1):
        x = side * 1.743
        _board(g, ash, x, 0, 0.374, 0.095, 1.363, 0.676)
        _board(g, walnut_end, x, 0, 0.026, 0.081, 1.312, 0.036)
        for k in (-1, 1):
            g.turn(iron, x, k * 0.582, [(0, 0.025), (0.004, 0.028), (0.013, 0.028)], 12, flat_caps=True)
            _board(g, ash, x, k * 0.647, 0.374, 0.112, 0.079, 0.677)
        for z in (0.091, 0.651):
            _board(g, oak, x, 0, z, 0.111, 1.22, 0.11)
            for a in (-1, 1):
                g.rod(walnut, (x + side * 0.054, a * 0.56, z), (x + side * 0.056, a * 0.56, z), 0.011, 12)
        for i in range(3):
            _board(g, ash, x + side * 0.048, (i - 1) * 0.396, 0.371, 0.011, 0.384, 0.43, 0.004, 0.001)
        _board(g, oak, 0, side * 0.603, 0.674, 3.397, 0.052, 0.084)
        # Leave the joint against the eight boards square. Roll the two free
        # corners and the upper edge of the breadboard end under the wrist.
        rings = []
        for z, t in ((0.712, 0.004), (0.716, 0), (0.78, 0), (0.786, 0.002), (0.788, 0.008)):
            edge = [(u, v) for u, v in _rect(0.088 - 2 * t, 1.424 - 2 * t, 0.038 - t, 5) if u > 0]
            edge.sort(key=lambda p: p[1])
            end = [(1.737, -0.712 + t)] + [(1.781 + u, v) for u, v in edge] + [(1.737, 0.712 - t)]
            rings.append([(side * u, v, z) for u, v in end[::side]])
        _rings(g, maple_end, rings)
        for k in (-1, 1):
            g.turn(oak, side * 1.776, k * 0.597, [(0.787, 0.008), (0.78825, 0.008)], 12)
    _board(g, oak, 0, 0, 0.592, 3.395, 0.079, 0.24)
    _board(g, walnut, 0, 0, 0.475, 3.396, 0.087, 0.018)
    g.box(ash, 0, 0, 0.731, 3.476, 1.391, 0.044)
    for i in range(8):
        _board(
            g,
            maple if i in (0, 1, 3, 4, 7) else maple_light,
            0,
            (i - 3.5) * 0.174,
            0.77,
            3.474,
            0.17385,
            0.036,
            0.001,
            0.00028,
            div=1,
            split=True,
        )
    for side in (-1, 1):
        _board(g, maple, 0, side * 0.704, 0.75, 3.475, 0.016, 0.076, 0.004, 0.0019)
        _board(g, walnut, 0, side * 0.7118, 0.729, 3.475, 0.0019, 0.004, 0.0006, 0.0003)


def table(coll, pos, angle=0, variant=0):
    """A 3.65 m library table, six independent upholstered chairs and loose objects."""
    desk = _place(coll, pos, angle, "Study table   /   pegged maple and ash", "desk", _desk)
    rng = Random(45021 + variant)

    def put(x, y, a, key, name, f, h=0):
        return _place(coll, _local(pos, angle, x, y, h), angle + a, name, key, f)

    for side in (-1, 1):
        for j in [-1, 0, 1]:
            x = j * 1.126 + rng.uniform(-0.044, 0.044)
            y = 0.937 + rng.uniform(-0.055, 0.06)
            yaw = rng.uniform(-0.062, 0.062)
            if rng.random() < 0.112:
                y += 0.119
                yaw += rng.uniform(-0.28, 0.28)
            put(
                x,
                y * side,
                (0 if side > 0 else pi) + yaw,
                "chair",
                "Reader’s chair   /   bowed back, emerald wool",
                _seat,
            )
    if pos[0] < -40:
        put(
            -0.21, 0, rng.uniform(-0.08, 0.08), "condiments", "Refectory   /   cruets and napkins", _condiments, 0.788
        )
        if variant % 3 != 2:
            put(
                rng.choice([-1, 0, 1]) * 1.126,
                -0.372,
                rng.uniform(-0.17, 0.17),
                "tray",
                "Refectory   /   tea for one",
                _tray,
                0.788,
            )
        return desk
    xs = [-1.126, 0, 1.126]
    rng.shuffle(xs)
    j = variant % 3
    side = 1 if variant % 4 == 2 else -1
    put(
        xs.pop(),
        side * 0.381,
        (pi if side == 1 else 0) + rng.uniform(-0.14, 0.16),
        ("study", j),
        "Study   /   " + ["botanical plates", "pacing charts", "field journal"][j],
        lambda g: _study(g, j),
        0.788,
    )
    j = variant % 4
    put(
        xs.pop() + rng.uniform(-0.12, 0.12),
        rng.uniform(-0.08, 0.22),
        rng.uniform(-0.28, 0.21),
        ("folio", j),
        "Study   /   bound volumes",
        lambda g: _stack(g, j),
        0.788,
    )
    if variant % 4 in (0, 1):
        put(
            xs.pop(),
            -side * 0.37,
            (pi if side == -1 else 0) - 0.072,
            "notes",
            "Study   /   letter and glasses",
            _letter,
            0.788,
        )
    return desk


def decorate(coll, level, z):
    """Add only the library fittings, keeping the central aisle and entrances open."""

    def add(x, y, h, a, key, name, draw):
        return _place(coll, (x, y, h + z), a, name, key, draw)

    def plant(x, y, h=0):
        key = 0 if h else 1
        add(x, y, h, level * 0.438 + x, ("plant", key), "Spider plant   /   glazed pot", lambda g: _plant(g, key))

    def books(x, y, h, key):
        add(x, y, h, 0.227 * sin(x), ("folio", key), "Library   /   returns", lambda g: _stack(g, key))

    add(0, 0, 0, 0, "haunch", "Reading room   /   haunches and slot grilles", _brackets)
    add(-2.411, 147.311, 0, -0.11, "cart", "Library   /   returns trolley", _trolley)
    add(-2.33, 143.295, 0, 0, "magazines", "Periodicals   /   slanted display", _periodicals)
    plant(-2.88, 143.295, 1.058)
    books(-1.681, 143.295, 1.058, 1)
    add(-3.724, 143.262, 0, 0.1, "ottoman", "Reading room   /   emerald ottoman", _pouf)
    add(2.694, 143.295, 0, 0, "catalogue", "Library   /   brass-pull index drawers", _catalogue)
    plant(3.274, 143.331, 0.95)
    books(2.17, 143.205, 0.95, 0)
    add(1.419, 143.352, 0, -0.176, "stool", "Reading room   /   orange step", _stool)
    for t in (-1, 1):
        plant(t * 4.268, 156.526)
        # Beyond the parquet joint, between the first pilaster and the
        # bookcase. The old rim sat inside the capsule at Y = 134.48.
        plant(t * 5.205, 135.12)
        for i in (0, 3, 5):
            j = (level + i + 2 * t) % 5
            add(
                t * 5.445,
                136.8 + 2.79 * i,
                2.331,
                -t * pi / 2,
                ("archive", j),
                "Library   /   annual records",
                lambda g, j=j: _archive(g, j),
            )
        for i in range(3):
            add(t * 1.444, 144.713 + 4.49 * i, 0, pi / 2 * t, "stool", "Stacks   /   orange step", _stool)
