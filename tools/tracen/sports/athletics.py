"""Tracen sports precinct. Run once in the assembly, after clearing the default scene.

Site coordinates in metres, with the theatre rotated to face east. Repeated fittings
share mesh data. The stadium, indoor sports buildings and stage remain separate."""

from math import cos, pi, sin

from sports import site
from sports.fitness import plazas, tennis_club, training_room
from sports.fittings.athletics_detail import populate
from sports.gymnasium import gymnasium
from sports.pool import pool_hall
from sports.rehearsal import west_hall
from sports.site import Part, brass, district, lead, light, mat, rnd, row, sport, stone
from sports.theatre import bandshell
from sports.track import course, grandstand, masts

course()
grandstand()
masts()
bandshell()
gymnasium()

STUDIES = [
    ("stage", "31   /   Amphitheater", (146, 116.8, 1.65), (105, 117, 4.12), 24),
    ("deck", "32   /   Track viewing deck", (-19, 204, 6.17), (35, 251, 8), 30),
    ("turf", "33   /   Training straight", (57, 244, 1.72), (0, 222, 5), 29),
    ("bend", "34   /   First turn", (124, 245, 1.6), (168, 249, 5), 31),
    ("gym", "35   /   Gymnasium", (98.5, 38, 1.62), (99.3, 73, 4.11), 21),
]

pool_hall()
STUDIES.append(("pool", "36   /   Aquatics", (138.35, 38.73, 3.22), (142.1, 66, 4.69), 21))

tennis_club()
training_room()
plazas()
STUDIES += [
    ("fitness", "37   /   Strength and conditioning", (166, 30.7, 1.51), (166.2, 41.5, 1.63), 22),
    ("tennis", "38   /   Tennis courts", (86.93, 22.92, 1.63), (108, 18.45, 3.32), 26),
    ("dirt", "39   /   Dirt track", (-7, 230, 1.69), (-120, 233, 6.21), 24),
]

studio = district("Training • dance and rehearsal hall", sport)
deep_blue = mat("Foam roller", "304979", 0.74)
west_hall(studio, deep_blue)
STUDIES.append(("dance", "40   /   Dance studio", (-38.3, 165.27, 1.47), (-25.4, 177.089, 1.736), 24))


def east_garden():
    precinct = district("Sports • walkways and trees", sport)
    plant = globals().get("sources", {}).get("garden", {}).get("tree")
    if plant:
        groves = [(85.0, y, rnd.uniform(8.8, 12.4)) for y in (96, 104, 114, 122, 131, 138, 147)]
        groves.extend((x, 159.4, rnd.uniform(8.35, 11.8)) for x in (96, 103, 122, 129, 136, 145, 154, 162))
        # Keep the seed order. Centre the replanted trees on the grass verge,
        # leaving the bank, plaza entrance and curved seating clear.
        groves.extend((x, 85.05, rnd.uniform(6.3, 7.8)) for x in (164.25, 108.25, 119.75, 141.75))
        groves.extend((x, 85.96, rnd.uniform(6.3, 7.8)) for x in (149, 157))
        groves.extend((x, 32.68, rnd.uniform(4.8, 5.4)) for x in (93, 99, 115, 120, 135, 152))
        groves.extend((x, 18.8, rnd.uniform(6.8, 8.5)) for x in (159, 166, 173))
        groves.extend((172.84, y, rnd.uniform(8.3, 11.75)) for y in range(76, 160, 9))
        for i, (x, y, h) in enumerate(groves):
            plant(x, y, h, 3915 + i, False, precinct)
    p = Part()
    p.pole(0, 0, 0, 0.26, 0.163, stone)
    p.pole(0, 0, 0.26, 0.72, 0.099, lead, 12, 0.072)
    p.pole(0, 0, 0.72, 3.16, 0.055, lead, 12, 0.041)
    p.pole(0, 0, 3.16, 3.28, 0.076, brass)
    p.pole(0, 0, 3.28, 3.39, 0.087, lead, 8, 0.227)
    p.pole(0, 0, 3.39, 3.788, 0.174, light, 8, 0.204)
    p.pole(0, 0, 3.788, 3.98, 0.271, lead, 8, 0.041)
    p.pole(0, 0, 3.98, 4.084, 0.032, brass)
    for i in range(8):
        a = i * pi / 4
        p.rod((0.174 * cos(a), 0.174 * sin(a), 3.385), (0.204 * cos(a), 0.204 * sin(a), 3.799), 0.015, lead, 5)
    centers = [(x, 30.367 if x in (100, 114) else 30.664) for x in (88, 100, 114, 127, 136, 152, 159, 175.38)]
    centers.extend((x, 79.01) for x in (88, 101, 117, 127, 137, 154, 166))
    centers.extend((164.97, y) for y in (91, 104, 116, 128, 141, 154))
    centers.extend((x, 162.53) for x in range(92, 165, 12))
    row(p, precinct, "Path lanterns", [((x, y, 0), 0) for x, y in centers])


east_garden()
DISTRICT_VIEWS, DISTRICT_REFS = populate(site, studio)
