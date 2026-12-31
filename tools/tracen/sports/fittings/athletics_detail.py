"""Fittings for the athletics precinct. All dimensions and drawing coordinates are metres.

The architecture is built in athletics.py. A small linked library lets a piece of
equipment be shared by the course, the stores and the practice rooms. The public
entry point is populate(), called once after the sports buildings have been framed."""

from sports.fittings.fitness_fittings import conditioning, fitness_details, racquets
from sports.fittings.kit import Kit
from sports.fittings.pool_fittings import natatorium
from sports.fittings.stage_fittings import auditorium, production
from sports.fittings.studio_fittings import studios
from sports.fittings.track_fittings import field, stand


def populate(a, studio):
    k = Kit(a, studio)
    stand(k)
    field(k)
    auditorium(k)
    production(k)
    natatorium(k)
    conditioning(k)
    racquets(k)
    studios(k)
    fitness_details(k)
    return VIEWS, REFS


VIEWS = [
    ("kitstore", "Equipment store", (17.22, 207.656, 1.355), (19.64, 202.907, 1.215), 19),
    ("homebank", "Covered stand", (-6.676, 202.632, 5.866), (-27.526, 196.713, 5.537), 27),
    ("farbank", "Team stand", (74.761, 393.395, 1.641), (92.816, 396.811, 1.82), 23),
    ("teamroom", "Team rooms", (93.233, 54.91, 1.62), (91.697, 49.48, 1.397), 19),
    ("lectern", "Assembly lectern", (105.095, 69.643, 1.796), (107, 74.269, 2.476), 29),
    ("lanes", "Poolside", (153.489, 45.854, 2.934), (141.773, 57.124, 2.93), 25),
    ("pulley", "Conditioning floor", (166.476, 46.712, 1.61), (168.998, 49.535, 1.27), 22),
    ("courtside", "Courtside", (103.64, 23.125, 1.286), (105.45, 24.46, 0.646), 29),
    ("ensemble", "Ensemble rehearsal", (-39.481, 174.929, 5.834), (-33.788, 174.837, 5.256), 21),
    ("barre", "Lantern studio", (-39.813, 163.678, 9.939), (-30.586, 176.899, 10.026), 24),
    ("keyboard", "Rehearsal piano", (-35.749, 175.698, 5.607), (-36.527, 177.381, 5.163), 31),
    ("hurdles", "Warm-up circuit", (-93.68, 290.51, 1.338), (-66.355, 294.436, 1.119), 37),
]
REFS = {
    "lectern": "academy/indoors/gymnasium/auditorium/lectern.png",
    "lanes": "academy/indoors/pool/pool-day.png",
    "pulley": "academy/indoors/gym/gym-day.png",
    "barre": "academy/indoors/dance-studio/dance-studio-day.png",
    "kitstore": "academy/indoors/equipment-room/equipment-room-day.png",
    "homebank": "academy/outdoors/track-viewing-deck/track-viewing-deck-day-empty.png",
}
