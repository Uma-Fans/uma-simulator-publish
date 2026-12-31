"""Chalk, lacquer and silverware on the classroom display wall.

Component space looks down +Y. Its X axis follows the width of the board,
Z is up and negative Y faces the desks. The rooms share mesh data, while
each paper notice can be positioned independently."""

from math import pi
from pathlib import Path
from random import Random

import bpy
from classroom_wall.board import _blackboard, _chalk, _notice
from classroom_wall.cabinets import (
    _cabinet,
    _diploma,
    _locker_bank,
    _prize_case,
    _tablet,
    _volumes,
)
from classroom_wall.trophies import _awards
from craft import instance


class _Letterpress:
    """Convert local type to mesh outlines. No font files leave the workshop."""

    def __init__(self):
        self.curve = bpy.data.curves.new("Letterpress matrix", "FONT")
        self.default = self.curve.font
        self.obj = bpy.data.objects.new("Letterpress matrix", self.curve)
        bpy.context.scene.collection.objects.link(self.obj)
        fonts = Path("/System/Library/Fonts")
        mincho = list(fonts.glob("*明朝*")) + [
            Path("/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc"),
            Path("C:/Windows/Fonts/msmincho.ttc"),
        ]
        western = [
            fonts / "Supplemental/Times New Roman.ttf",
            Path("C:/Windows/Fonts/times.ttf"),
            Path("/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf"),
        ]
        sans = list(fonts.glob("*角*W6.ttc")) + mincho
        self.faces = {}
        for face, paths in [("jp", sans), ("formal", mincho), ("en", western)]:
            file = next((f for f in paths if f.is_file()), None)
            self.faces[face] = bpy.data.fonts.load(str(file)) if file else None
        if not self.faces["jp"]:
            raise FileNotFoundError("Teaching wall requires a Japanese Mincho font.")
        self.cache = {}

    def close(self):
        bpy.data.objects.remove(self.obj, do_unlink=True)
        bpy.data.curves.remove(self.curve)
        for face in self.faces.values():
            if face:
                bpy.data.fonts.remove(face)
        self.cache.clear()

    def imprint(self, g, material, line, x, d, z, width, height=None, face="jp", bend=None):
        if (face, line) not in self.cache:
            self.curve.body = line
            self.curve.font = self.faces[face] or self.default
            self.curve.resolution_u = 4 if face == "en" else 2
            obj = self.obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
            mesh = obj.to_mesh()
            xmin, xmax = min(v.co.x for v in mesh.vertices), max(v.co.x for v in mesh.vertices)
            ymin, ymax = min(v.co.y for v in mesh.vertices), max(v.co.y for v in mesh.vertices)
            vs = [
                ((v.co.x - xmin) / (xmax - xmin) - 0.5, (v.co.y - ymin) / (ymax - ymin) - 0.5)
                for v in mesh.vertices
            ]
            fs = [tuple(p.vertices) for p in mesh.polygons]
            self.cache[face, line] = (vs, fs, (ymax - ymin) / (xmax - xmin))
            obj.to_mesh_clear()
        vs, fs, ratio = self.cache[face, line]
        h = height if height is not None else ratio * width
        verts = [
            (x + u * width, -d - (bend(x + u * width, z + v * h) if bend else 0), z + v * h) for u, v in vs
        ]
        g.add(material, verts, fs)


def _library(parent, origin):
    press = _Letterpress()
    items = []
    notices = []

    def item(g, label, bevel=0, loc=(0, 0, 0)):
        # X aligns with +Y of the school. Negative local Y points into the room.
        obj = g.finish(
            "Wall master   /   " + label,
            parent,
            (origin[0] - loc[1], origin[1] + loc[0], origin[2] + loc[2]),
            pi / 2,
            bevel,
        )
        items.append((obj, label, loc))
        return obj

    try:
        item(_blackboard(), "Oak frame, slate and chalk rail", 0.002)
        item(_chalk(), "Chalk and strapped brushes", 0.001).modifiers["Edge highlights"].segments = 1
        item(_tablet(press), "Eclipse tablet", 0.0017)
        commendations = [
            ("学級対抗競走", "優勝", "見事な走りを", "六月吉日"),
            ("春季記録会", "敢闘賞", "果敢な挑戦を", "四月吉日"),
            ("学園文化祭", "優秀賞", "豊かな発想を", "十月吉日"),
            ("校内駅伝大会", "準優勝", "見事な団結を", "十一月吉日"),
        ]
        for x, lines in zip((-4.558, -3.551, 3.551, 4.558), commendations, strict=True):
            item(_diploma(press, *lines), "Commendation   /   " + lines[0], 0, (x, -0.021, 3.1285))
        shells, hardware = _locker_bank()
        item(shells, "Apple green locker bank", 0.0038).modifiers["Edge highlights"].segments = 1
        item(hardware, "Locker escutcheons and hinges")
        cabinet, bucket = _cabinet()
        item(cabinet, "Pressed-steel supplies cupboard", 0.0044)
        item(bucket, "Bucket, bail and louvres")
        item(_volumes(press), "Class journals and files", 0.0008)
        case, glasswork = _prize_case(press)
        item(case, "Quartered walnut prize cabinet", 0.003).modifiers["Edge highlights"].segments = 1
        item(glasswork, "Inset cabinet glazing and fittings")
        item(_awards(press), "Trophies, ribbons and photograph")
        item(_notice(press, 4), "June events", 0, (-3.152, 0.051, 2.172))
        for i in range(4):
            g = _notice(press, i)
            notices.append(g.finish("Notice   /   " + str(i + 1), parent, origin, pi / 2))
    finally:
        press.close()
    return items, notices


_prototypes = None


def furnish(parent, x, y, z, code):
    """Attach a complete teaching wall at (x,y,z) with a per-form notice arrangement."""
    global _prototypes
    first = _prototypes is None
    if first:
        _prototypes = _library(parent, (x, y, z))
    items, notices = _prototypes
    for model, label, (u, v, w) in items:
        tag = f"{code}   /   {label}"
        if first:
            model.name = tag
        else:
            instance(model, tag, (x - v, y + u, z + w), pi / 2, parent)
    seed = Random(code)
    placements = [(-1.939, 2.278), (-1.72, 1.882), (-1.088, 2.35), (-0.758, 2.59)]
    if code != "1A":
        seed.shuffle(placements)
    drift = 0 if code == "1A" else seed.uniform(-0.15, 0.77)
    for i, (model, (u, h)) in enumerate(zip(notices, placements, strict=True)):
        tag = f"{code}   /   School circular {i + 1}"
        page = model if first else instance(model, tag, (x, y, z), pi / 2, parent)
        page.name = tag
        page.location = (x + 0.1097, y + u + drift, z + h)
        page.rotation_euler = (0, seed.uniform(-0.031, 0.031), pi / 2)
