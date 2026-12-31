"""The two residence quadrangles, built in local bay coordinates.

Each house faces local -Y. Room templates use metres and share their mesh
across the eight blocks, with variations in the fabrics and personal effects."""

from lodgings.bedrooms import shared_rooms
from lodgings.commons import circulation_detail, reading, refectory, salon
from lodgings.facades import dorm_facade, quadrangle_roofs
from lodgings.grounds import grounds, lane
from lodgings.site import at_house, coordinates, plots, stories
from lodgings.structure import structure
from lodgings.twins import bedding, bedside, curtains, desks, twin_detail
from lodgings.utilities import bathroom, kitchen, laundry

sources = globals().get("sources", {})

STUDIES = [
    ("dormwalk", "41   /   Residence avenue", (-29.71, -29.0, 1.42), (-16.9, -74.0, 1.42), 23, 0.015),
    ("twin", "42   /   Twin room", (-5.886, -33.075, 5.278), (-10.95, -33.416, 5.286), 19.2),
    ("dorms", "43   /   Residence courts", (93.0, 59.0, 104.0), (-29, -92, 3), 34),
]


def district_view(key, label, pos, target, lens, shift=0):
    return key, label, coordinates(plots[0], *pos), coordinates(plots[0], *target), lens, shift


DISTRICT_VIEWS = [
    district_view("hall-door", "Residence entrance", (3.911, -11.807, 1.74), (-0.739, -1.139, 1.802), 25, 0.034),
    district_view("hall-stairs", "Stair landing", (1.438, 7.498, 5.517), (-0.287, 2.413, 5.591), 23, 0.038),
    district_view("hall-lounge", "Common room", (6.712, 0.356, 1.648), (7.724, 4.697, 1.542), 14.8, 0.018),
    district_view(
        "hall-dining", "Residence dining room", (-12.375, -0.061, 1.984), (-5.226, 3.81, 1.592), 22, 0.013
    ),
    district_view(
        "hall-desk", "Twin room writing desk", (-10.38, 1.757, 5.784), (-12.597, 3.047, 5.047), 39, 0.031
    ),
    district_view("hall-single", "Single room", (9.145, 10.166, 5.395), (12.414, 10.469, 4.799), 16.8, 0.035),
    district_view("hall-walk", "Garden gallery", (7.528, 6.251, 5.441), (7.876, 21.602, 5.251), 26, 0.018),
    district_view(
        "hall-garden", "Courtyard reading garden", (0.014, 10.689, 1.543), (0.711, 24.811, 1.451), 23, 0.055
    ),
    district_view(
        "hall-kitchen", "Resident kitchen", (2.261, 35.981, 5.716), (2.281, 38.199, 5.012), 15.95, 0.025
    ),
]
DISTRICT_REFS = {"hall-lounge": "academy/indoors/lounge/lounge-crowded.png"}
dorm_facade()
quadrangle_roofs()
structure()
lane(sources)

bedding()
curtains()
bedside()
desks()
at_house('Twin pendant', -10.4, 1.24, 6.962, 109, 1.137)
at_house('Vestibule', 0, -0.79, 3.53, 79, 1.1)

salon()
refectory()
bathroom()
laundry()
kitchen()
reading()
grounds(sources)
twin_detail()
circulation_detail()
shared_rooms()
for z in stories:
    at_house('Stair light', 0, 5.372, z + 3.039, 161, 1.8)
    at_house('Landing', 0, 0.85, z + 3.028, 91, 0.93)
