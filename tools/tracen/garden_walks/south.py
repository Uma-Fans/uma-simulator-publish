"""Quiet gardens on the far side of the two residence courts.

The paths meet each of the three lanes between residence blocks. Both circuits
are modelled with broad curves so their stone edging can follow the walk."""

from garden_walks.chess import game_court
from garden_walks.dry_garden import stillness
from garden_walks.paths import pave, walk
from garden_walks.pavilion import shelter
from garden_walks.promenade import armillary, directions, roses
from garden_walks.site import E, W, Y, green, reserved, rng, routes

sources = globals().get("sources", {})

for s, xx, x0 in [(-1, W, -87), (1, E, 29)]:
    h = 53 if s < 0 else 84
    jx = x0 + 42 * s
    end = xx + s * h
    north = [(jx, Y + 32), (xx - s * 16, Y + 43), (xx + s * 12, Y + 46), (end - s * 17, Y + 35), (end, Y)]
    loop = [(jx, Y)] + north + [(u, 2 * Y - v) for u, v in reversed(north[:-1])]
    garden_name = "West" if s < 0 else "East"
    walk(garden_name + " circuit", loop, 3.16, True, 0.055)
    for j in [-1, 1]:
        walk(
            garden_name + (" northern link" if j > 0 else " southern link"),
            [(x0, Y + j * 32), (x0 + s * 16, Y + j * 32), (x0 + s * 29, Y + j * 32), (jx, Y + j * 32)],
            2.68,
            z=0.058,
        )
    walk(garden_name + " middle lane", [(x0, Y), (jx, Y), (xx - s * (14 if s < 0 else 0), Y)], 3.22, z=0.058)
walk(
    "West gravel circuit",
    [
        (W + 14, Y),
        (W + 14, Y + 7.6),
        (W + 10, Y + 9.5),
        (W, Y + 9.5),
        (W - 10, Y + 9.5),
        (W - 14, Y + 7.6),
        (W - 14, Y),
        (W - 14, Y - 7.6),
        (W - 9, Y - 9.6),
        (W + 9, Y - 9.6),
        (W + 14, Y - 7.6),
    ],
    2.55,
    True,
    0.055,
)
walk("Stone garden return", [(W - 14, Y), (W - 26, Y - 1), (W - 39, Y + 5), (W - 53, Y)], 2.55, z=0.058)
walk("Armillary walk", [(E, Y), (E + 24, Y), (183, Y), (206, Y)], 3.22, z=0.058)
pave()


def woodland():
    tree = sources.get("garden", {}).get("tree")
    if not tree:
        return
    trunks = []
    for side, xmin, xmax, count in [(-1, -229, -119, 79), (1, 63, 229, 127)]:
        for i in range(count):
            for attempt in range(48):
                x = rng.uniform(xmin, xmax)
                y = rng.uniform(-154, -31)
                if side < 0 and (abs(x - W) < 23 and abs(y - Y) < 22):
                    continue
                if side > 0 and (
                    min((x - E) ** 2 + (y - Y) ** 2, (x - 183) ** 2 + (y - Y) ** 2) < 210
                    or 82 < x < 114
                    and abs(y - Y) < 8
                ):
                    continue
                if any((x - u) ** 2 + (y - v) ** 2 < r * r for u, v, r in trunks):
                    continue
                if any((x - u) ** 2 + (y - v) ** 2 < r * r for u, v, r in reserved):
                    continue
                h = rng.uniform(6, 14.3)
                # Keep a small centre opening where the annular bed meets the eastern lane.
                if 63 < x < 66 and -81 < y < -78:
                    x -= 1.19
                trunks.append((x, y, h * 0.411))
                tree(x, y, h, 1302 + len(trunks), group=green)
                break


stillness()
shelter()
game_court()
roses()
armillary()
woodland()
directions()

DISTRICT_VIEWS = [
    ("karesansui", "Four islands", (W + 10.949, Y - 8.049, 1.655), (W - 1.857, Y + 4.13, 1.156), 29),
    ("cypress", "Cypress shelter", (W - 10.812, Y + 8.161, 1.688), (W - 0.89, Y + 9.57, 2.226), 27),
    ("celadon", "Morning tea", (W + 0.944, Y + 10.53, 1.529), (W - 0.073, Y + 9.453, 0.919), 41),
    ("roses", "Under the roses", (86.193, Y - 0.477, 1.496), (106.37, Y + 0.083, 2.219), 23),
    ("gambit", "Queen’s gambit", (126.749, Y - 4.459, 1.895), (121.479, Y + 0.651, 0.201), 26),
    ("armillary", "Armillary glade", (176.199, Y - 4.399, 1.48), (183, Y, 2.031), 26),
]
# Continue along the clear rear edge of the deck from landing to landing.
gate = [
    (W + 4.6, Y + 10.137, 0.055),
    (W + 4.402, Y + 10.137, 0.1695),
    (W + 3.8, Y + 10.137, 0.3985),
    (W + 3.55, Y + 10.137, 0.512),
    (W + 3.12, Y + 10.67, 0.512),
]
r = routes["West gravel circuit"]
b = next(i for i, v in enumerate(r) if v[0] < W + 5.6)
e = next(i for i, v in enumerate(r) if v[0] < W - 5.6)
routes["West gravel circuit"] = r[:b] + gate + [(2 * W - x, y, z) for x, y, z in reversed(gate)] + r[e:]
PATHS = {
    n: v for n, v in routes.items() if n not in ("West middle lane", "East middle lane", "Armillary walk")
}
PATHS["Cypress entrance"] = routes["West middle lane"] + r[:b] + gate + [(W, Y + 10.67, 0.512)]
PATHS["Rose walk to chess"] = [
    (29, Y, 0.058),
    (E - 5.36, Y, 0.091),
    (E - 4.49, Y - 4.382, 0.091),
    (E + 4.49, Y - 4.382, 0.091),
    (E + 5.73, Y, 0.091),
]
PATHS["Compass walk"] = [
    (E + 5.73, Y, 0.091),
    (180, Y, 0.058),
    (181, Y - 2.45, 0.084),
    (185, Y - 2.45, 0.084),
    (186, Y, 0.084),
    (206, Y, 0.058),
]
