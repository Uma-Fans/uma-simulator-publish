"""Offices in the east return, aligned to the exterior school windows.

The trainer office looks into the northwest corner. The council suite looks
west toward the central window group, with the entrance through its vestibule."""

from east_return.council import cabinet, carpet, couch, council_shell
from east_return.council_desks import council_tables
from east_return.fittings import binding, border, rose, rug
from east_return.meeting import board, meeting_area
from east_return.trainer import cupboards, trainer_shell, trainers_desk

STUDIES = [
    ('trainer', '52   /   Trainer office', (52.69, 96.76, 1.52), (47.65, 104.0, 1.425), 20.8, 0.017),
    ('council', '53   /   Student council', (53.244, 98.297, 6.067), (45.0, 100.18, 5.895), 15.6, 0.009),
]

trainer_shell()
cupboards()
trainers_desk()
meeting_area()
board()

council_shell()
carpet(0, 2.243, 3.29, 1.721, rose, binding)
carpet(0, -0.42, 3.876, 2.869, rug, border)
for sign in (-1, 1):
    couch(sign)
cabinet()
council_tables()
