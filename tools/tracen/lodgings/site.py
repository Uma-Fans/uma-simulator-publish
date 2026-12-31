"""Residence plots, shared materials, local placement and instancing."""

from math import cos, pi, sin
from random import Random

from craft import collection, glazing, instance, lamp, mat

district = collection("Residences   /   The dormitory lane")
street = collection("Avenue   /   trees, ironwork and pavements", district)
blocks = [collection("West   /   red zinc", district), collection("East   /   blue zinc", district)]
rng = Random(321)
center = -29.0
stories = [(0.45 + 3.5 * i) for i in range(4)]
plots = [(s, center - s * 18.0, -44.0 - 32 * i, i) for s in (-1, 1) for i in range(4)]

plaster = mat("Dorm   •   almond roughcast", "e9d6b9", grain=36, other="e0ceb8", bump=0.004)
plinth = mat("Dorm   •   plum granite", "816953", grain=23, other="a18870", bump=0.003)
ribbon = mat("Dorm   •   ochre stone", "c4a684", grain=23, other="b6916e", bump=0.002)
jamb = mat("Dorm   •   pale buff stone", "eddac3")
reveal = mat("Dorm   •   shadow line", "655a57")
blue = mat("Dorm   •   lake blue zinc", "428bb7", 0.42, 0.18, grain=3, other="4381aa", bump=0.003)
red = mat("Dorm   •   vermilion zinc", "de676c", 0.42, 0.18, grain=3, other="d45053", bump=0.003)
zinc = mat("Dorm   •   standing seams", "b2b7c2", 0.29, 0.59)
bronzed = mat("Dorm   •   bronze frames", "6d5242", 0.37, 0.24)
panes = mat("Dorm   •   reflected sky", "94bed5", 0.115, 0.38, glow=0.05, night=0.75)
night_glow = mat("Dorm   •   bedside globes", "fff2cd", 0.4, glow=1.45, night=3.0)
wool = mat("Dorm   •   cornflower carpet", "898ebf", 0.9, grain=57, other="a1a8d5", bump=0.0015)
cotton = mat("Dorm   •   cotton white", "f2fafc", 0.94, grain=53, other="ccdeea", bump=0.0007)
linen = mat("Dorm   •   bleached linen", "daf2ff", 0.9, grain=48, other="abc9de", bump=0.001)
peppermint = mat("Dorm   •   silk mint", "93db92", 0.8)
citrus = mat("Dorm   •   poplin lemon", "ffe982", 0.74)
thistle = mat("Dorm   •   thistle canvas", "c680d8", 0.81)
corn = mat("Dorm   •   cornflower cotton", "84b1e5", 0.75)
orchid = mat("Dorm   •   violet tweed", "9461b6", 0.91, grain=100, other="80569d", bump=0.002)
celery = mat("Dorm   •   leaf ottomans", "bbde68", 0.87, grain=70, other="a7cc60", bump=0.002)
steel = mat("Dorm   •   brushed nickel", "cbd1d9", 0.25, 0.7)
dove = mat("Dorm   •   pension plaster", "ebe8c9", 0.82, grain=26, other="d5dec9", bump=0.0012)
cedar = mat("Dorm   •   teak casework", "875638", 0.47, grain=8, other="ad734b", bump=0.002)
ash = mat("Dorm   •   blond maple", "ecb974", 0.47, grain=11, other="d39159", bump=0.002)
bluepaint = mat("Dorm   •   cornflower enamel", "76abdf", 0.32, 0.19)
jade = mat("Dorm   •   glazed ceramic", "9dd9cc", 0.23)
leaf = mat("Dorm   •   aralia tops", "679e37", 0.65)
forest = mat("Dorm   •   aralia shade", "436b26", 0.63)
petal = mat("Dorm   •   rose envelopes", "ec8799", 0.75)
rice = mat("Dorm   •   rice paper", "f5edde", 0.64)
road = mat("Dorm   •   blue-grey tarmac", "818b9a", 0.78, grain=60, other="b0b5b9", bump=0.009)
soft = glazing("Dorm   •   clear bronze glazing", "acd0dc", 0.81)
boards = mat(
    "Dorm   •   maple plank floor",
    "f5c780",
    0.54,
    grain=14,
    other="d58e50",
    bump=0.0035,
    coursing=(1.63, 0.143, "a36e48", 0.0017, 0.3),
    floor=True,
)


def coordinates(plot, x, y, z=0):
    side, cx, cy, _ = plot
    return cx - side * y, cy + side * x, z


houses = [
    collection(f"{'West' if s > 0 else 'East'} {i + 1}   /   Rooms and grounds", blocks[int(s < 0)])
    for s, x, y, i in plots
]
tile = mat(
    'Dorm   •   celadon wall tiles', 'b8d8d5', 0.34, other="94bbb9", coursing=(0.258, 0.144, 'ddd9c8', 0.002, 0.0)
)
terrazzo = mat(
    'Dorm   •   porcelain floor',
    'dadbd1',
    0.32,
    other="d1c9b7",
    coursing=(0.356, 0.356, 'a5a79f', 0.001, 0.0),
    floor=True,
)
moss = mat('Dorm   •   sage wainscot', 'a1ae78', 0.52, grain=6, other='a9ba7d')
nightlight = mat('Dorm   •   opal diffusers', 'fff0c5', 0.4, glow=9.5, night=13.4)
flax = mat('Dorm   •   flax', 'fff5da', 0.8, grain=46, other='e0d0b4', bump=0.001)
tomato = mat('Dorm   •   vermilion mohair', 'b64132', 0.74, grain=57, other='e17263', bump=0.0014)
ink = mat('Dorm   •   lacquer', '3b4354', 0.26, 0.22)
visor = mat('Dorm   •   display glass', '1a2634', 0.18, 0.3)
ochre = mat('Dorm   •   chamois leather', 'ce8c48', 0.6)
dark = mat('Dorm   •   cast shadow', '393435', 0.74)
pebble = mat('Dorm   •   pebbled path', 'cbbaa0', 0.8, grain=30, other='b6a387', bump=0.005)
prints = [wool, tomato, jade, celery, thistle, corn, ochre, bluepaint, orchid]
profiles = [(corn, celery, petal), (tomato, citrus, celery), (jade, thistle, citrus), (orchid, petal, jade)]


def place_many(mesh, name, rows, bevel=0, *, segments=2):
    """One object per destination, each linked to one template for the joinery."""
    for k, (x, y, z, angle, style) in enumerate(rows):
        for j, plot in enumerate(plots):
            side, _, _, index = plot
            tag = f"{'West' if side > 0 else 'East'} {index + 1}   /   {name}"
            pos = coordinates(plot, x, y, z)
            if not k and not j:
                obj = mesh.finish(tag, houses[j], pos, angle + side * pi / 2, bevel)
                if bevel:
                    obj.modifiers["Edge highlights"].segments = segments
                first = obj
            else:
                obj = instance(first, tag, pos, angle + side * pi / 2, houses[j])
            swaps = {blue: red} if side > 0 else {}
            if style is not None:
                choice = (style + index + int(side > 0) * 2) % len(profiles)
                swaps.update(zip(profiles[0], profiles[choice]))
            for source, replacement in swaps.items():
                if source in mesh.slots:
                    slot = obj.material_slots[mesh.slots[source]]
                    slot.link = 'OBJECT'
                    slot.material = replacement


def repeat(mesh, label, bevel=0):
    place_many(mesh, label, [(0, 0, 0, 0, None)], bevel)


def join(m, source, x=0, y=0, z=0, angle=0):
    """Place a bay with its front towards the exterior."""
    a, b = cos(angle), sin(angle)
    off = len(m.v)
    m.v.extend((x + u * a - v * b, y + u * b + v * a, z + w) for u, v, w in source.v)
    m.smooth.extend(i + len(m.f) for i in source.smooth)
    m.f.extend(tuple(i + off for i in f) for f in source.f)
    remap = [m.slots.setdefault(material, len(m.slots)) for material in source.slots]
    m.indices.extend(remap[i] for i in source.indices)


def at_house(name, x, y, z, power, radius):
    for j, p in enumerate(plots):
        lamp(
            'Dorm   /   ' + name,
            houses[j],
            coordinates(p, x, y, z),
            power,
            power * 1.34,
            (1, 0.927, 0.809),
            radius,
            'AREA',
        )


sage_moss = mat("Dorm   •   landing felt", "718367", 0.865)
