"""Build the matching supports, surfaces and obstacles for each motion clip."""

from math import atan, cos, pi, sin

import numpy as np
from mathutils import Matrix
from studio_props import ENTRIES, T, blocks, level_frame, mesh, place


def set_piece(name, blocks_data, frames, matrices):
    place(blocks(name, blocks_data), frames, matrices)


def stairs(frames, roots):
    deck = [('d1b891', (0, 118.25, .04), (1.45, 6.50, .12))]
    for i in range(13):
        z = .12 + (i+1)*.175
        y = 121.5 + (i+.5)*.34
        deck.extend([('be9974', (0, y, z-.107), (1.42, .347, .193)),
                     ('ddb88c', (0, y-.014, z-.025), (1.45, .387, .05)),
                     ('dda85a', (0, y-.175, z-.013), (1.46, .016, .028))])
    deck.append(('d1b891', (0, 126.96, 2.315), (1.45, 2.08, .16)))
    set_piece("Thirteen maple treads", deck, frames, [w @ T((-1.4, 0, 0)) for w in roots])


def coaching_wall(frames, rows, roots):
    top = next(row["lip"] for row in rows if row["lip"] is not None)
    y = -rows[0]["face"]
    wall = [('91a9b4', (.0, y+.165, top/2), (1.28, .33, top)),
            ('337d7a', (0, y+.165, top-.037), (1.3, .344, .074)),
            ('c6d4da', (0, y+.72, top-.085), (1.28, .78, .17))]
    for i in range(1, 10):
        wall.append(('aec5cd', (0, y-.001, i*.22), (1.28, .003, .009)))
    set_piece("Wall section", wall, frames, [w @ T((24.5, 0, 0)) for w in roots])


def swim_lane(frames, rows, roots):
    # Open underwater cutaway. The waterline follows the basin, while two
    # thin lane markers let the viewer read the roll through the stroke.
    rim = 144 + 7.496
    water = rows[0]["water"]
    pool = [('a4c5d1', (rim+.43, 52, 1.35), (.86, 13, .62)),
            ('e7e8da', (rim+.43, 52, 1.644), (.87, 13, .034)),
            ('f7efdc', (rim+.21, 52, 1.679), (.468, 13, .107)),
            ('258589', (rim+.43, 52, 1.581), (.875, 13, .038))]
    for i in range(12):
        pool.append(('3d919d', (rim+.03, 46+i, 1.733), (.055, .42, .006)))
    set_piece("Pool coping", pool, frames, roots)
    marks = []
    for i in range(21):
        marks.append(('2d8ba4' if i%4 else 'e09b51', (-.73, (i-10)*.16, water), (.064, .128, .048)))
    marks.append(('8dd5de', (-.73, 0, water-.023), (.012, 3.55, .014)))
    set_piece("Waterline", marks, frames, [T((0, 0, -r["root"][1])) for r in rows])


def ladder(frames, roots):
    """Match both steel rails and the five rungs in pool_hall."""
    points, faces = [], []
    for center in (45.84 - .343, 45.84 + .343):
        rail = [(136.15, 1.717, 0)]
        rail += [(136.43 - .28*cos(pi*i/12), 2.167 + .28*sin(pi*i/12), pi*i/12)
                 for i in range(13)]
        rail.append((136.71, .317, pi))
        for i, (x, z, tilt) in enumerate(rail):
            base = len(points)
            for j in range(12):
                r = .039*cos(j*pi/6)
                points.append((x + r*cos(tilt), center + .039*sin(j*pi/6), z - r*sin(tilt)))
                if i:
                    a, b = base+j, base+(j+1) % 12
                    faces.append((a-12, b-12, b, a))
    place(mesh("Rolled ladder rails", points, faces, ["869aad"], None), frames, roots)
    steps = [('72879b', (136.71, 45.84, .41+.266*i), (.155, .687, .038)) for i in range(5)]
    set_piece("Ladder rungs", steps, frames, roots)


def basin_section(clip, frames, rows, roots):
    """The near side and top of the water are open for the underwater cameras."""
    side = clip in ("plunge", "ladder")
    approach = clip == "ladder"
    water = rows[0]["water"]
    span = 15. if clip == "splash" else 6.6
    end = 44.515
    # Cut through the push-off point. Keep only the far-side lane rope,
    # at its real height and lateral position, so it never masks a hand.
    if side:
        start, middle = (44.86 if approach else 56.), 137.75
        facing = T((136.53, 46.5 if approach else 57., 0)) @ Matrix.Rotation(-pi/2, 4, 'Z')
        if approach:
            ladder(frames, roots)
    else:
        line = 144 if clip == "dive" else 141.5
        start = end
        middle = 145.25 if clip == "dive" else 142.75
        facing = T((144., end, 0))
    deck = [('7399ac', (0, -1.77, 1.52), (2.18, 3.54, .22)),
            ('e7ece6', (0, -1.77, 1.642), (2.20, 3.54, .038)),
            ('f7efdc', (0, -.24, 1.679), (2.25, .48, .107)),
            ('168495', (0, -.018, 1.573), (2.25, .04, .049))]
    for i in range(-3, 4):
        deck.append(('6e929d', (.31*i, -.24, 1.733), (.006, .47, .002)))
    if approach:
        deck = [(color, pos, (4.6, *size[1:])) for color, pos, size in deck[:4]]
        deck.extend(('6e929d', (.31*i, -.24, 1.733), (.006, .47, .002)) for i in range(-7, 8))
    set_piece("Coping section", deck, frames, [root @ facing for root in roots])
    y = start + span/2
    base = [('88c7d4', (middle, y, .15), (2.5, span, .06)),
            ('27688c', (middle, y, .181), (.204, span, .003))]
    for i in range(1, int(span*2)):
        base.append(('c7e3e3', (middle, start+.5*i, .1804), (2.5, .007, .0007)))
    if not side:
        base.append(('27688c', (middle, 46.406, .183), (1.01, .194, .003)))
    set_piece("Lane tiles", base, frames, roots)
    if side:
        # The one rope in this outer lane is in front of the camera.
        # Mark the wall's waterline instead to keep the legible section.
        marks = [('2898ab', (136.56, y, water), (.017, span, .027))]
        for i in range(int(span/.32)):
            marks.append(('6bc9d2', (136.56, start+i*.32+.16, water+.023), (.028, .185, .012)))
        set_piece("Water mark", marks, frames, roots)
    else:
        marks = [('2783a8', (line, y, water), (.017, span, .018))]
        for i in range(int(span/.17)):
            color = 'e46e50' if i < 7 or i % 12 == 0 else ('fbf1cf' if i % 3 == 0 else '109bad')
            marks.append((color, (line, start+i*.17+.08, water), (.092, .125, .078)))
        set_piece("Lane floats", marks, frames, roots)
    # Short open strokes show the water plane from the reverse angle.
    ripples = []
    for i in range(int(span*4)):
        for s in [-1, 1]:
            dx = (.84+.13*sin(5*i+s))*s
            ripples.append(('69c6d2', (middle+dx, start+i*.25+.13, water), (.26+.14*cos(i+s), .018, .005)))
    set_piece("Water surface", ripples, frames, roots)


def grid(frames, rows, roots):
    # One lane with the near partition cut away. Match the game's quadratic
    # 160 ms door release, 1.12 m pitch and hinge position.
    gate = [('27765f', (.56, y, 1.095), (.064, .065, 2.19)) for y in (-.86, .86)]
    gate += [('27765f', (.56, .0, z), (.05, 1.72, .035)) for z in [.26, 1.85]]
    gate += [('176347', (0, -.88, 2.17), (1.15, .057, .074)),
             ('e7b15d', (0, -.88, 2.12), (1.15, .057, .024))]
    set_piece("Stall", gate, frames, roots)
    for s in (-1, 1):
        items = [('465a64', (-s*.24, 0, z), (.48, .033, .03)) for z in [.59, .81, 1.075, 1.185]]
        items += [('587383', (-s*dx, 0, .89), (.032, .034, .643)) for dx in (.0, .48)]
        items += [('587383', (-s*.24, 0, 1.13), (.48, .045, .085))]
        hinges = []
        for i, w in enumerate(roots):
            t = min(1, max(0, (i-35)/(.16*60)))
            hinges.append(w @ T((s*.51, -.9, 0)) @ Matrix.Rotation(s*pi/2*t*(2-t), 4, 'Z'))
        # Once fully open, cut away the near door as well so that the
        # side camera can follow the hands and first two drive steps.
        end = 46 if s < 0 else len(frames)
        set_piece("Gate leaf", items, frames[:end], hinges[:end])


def floor_disk(color):
    # A round platform keeps the receding edge even across orthographic views.
    ring = [(4.5*cos(i*pi/64), 4.5*sin(i*pi/64)) for i in range(128)]
    pts = [(x, y, z) for z in (-.007, -.05) for x, y in ring]
    faces = [list(range(128))]
    for i in range(128):
        j = (i + 1) % 128
        faces.append((i, 128+i, 128+j, j))
    return mesh("Studio floor", pts, faces, [color], [])


def lane(clip, frames, rows, deck):
    # The studio travels with the athlete. Meter lines slide past at the
    # true ground speed, appearing and receding within the visible platform.
    travel = np.array([r["root"][:3] for r in rows])
    path = np.r_[0, np.cumsum(np.linalg.norm(np.diff(travel[:, [0, 2]], axis=0), axis=1))]
    rails = [('e1f4ed', (s*.7, 0, -.004), (.023, 8.62, .005)) for s in (-1, 1)]
    set_piece("Lane edges", rails, frames, deck)
    tick = [('fafaf4', (s*.62, 0, 0), (.13, .045, .006)) for s in (-1, 1)]
    for i in range(-4, int(path[-1])+5):
        d = path - i
        distance = np.abs(d)
        visible = np.flatnonzero(distance < 4.25)
        if visible.size:
            mats = [deck[k] @ T((0, d[k], 0)) @ Matrix.Diagonal((1, min(1, 4.25-distance[k]), 1, 1))
                    for k in visible]
            set_piece("Metre mark", tick, [frames[k] for k in visible], mats)
    if clip == "finish":
        tape = [('ecf4f4', (0, 0, -.002), (1.4, .095, .005)),
                ('27765f', (.72, 0, .75), (.068, .062, 1.5))]
        d = path - path[11]
        keep = np.flatnonzero(np.abs(d) < 4.38)
        set_piece("Finish line", tape, [frames[k] for k in keep], [deck[k] @ T((0, d[k], 0)) for k in keep])


def ground(clip, frames, rows, roots):
    field = clip in ("launch", "finish", "jump", "bound", "leap", "kick", "vault", "dash", "bank")
    shade = "c5e1d7" if field else "dfebf3"
    if clip in ("incline", "decline"):
        tilt = T((0, 0, rows[0]["level"])) @ Matrix.Rotation(-atan(rows[0]["grade"]), 4, 'X')
        ramp = [('c9d6da', (0, 0, -.071), (1.7, 11, .14))]
        for s in (-1, 1):
            ramp.append(('e4aa5b', (s*.82, 0, -.004), (.035, 11, .012)))
            for i in range(-7, 8):
                ramp.append(('719a9e', (s*.76, i*.7, -.004), (.095, .025, .012)))
        set_piece("Inclined walk", ramp, frames, [w @ tilt for w in roots])
        return
    if clip in ("upstairs", "downstairs", "flightup", "flightdown"):
        stairs(frames, roots)
        return
    if clip in ENTRIES:
        basin_section(clip, frames, rows, roots)
        return
    if clip == "swim":
        swim_lane(frames, rows, roots)
        return
    if clip == "climb":
        coaching_wall(frames, rows, roots)
    if clip == "launch":
        grid(frames, rows, roots)
    if clip in ("eat", "read"):
        if clip == "eat":
            items = [('b99068', (0, -.53, .74), (.78, .60, .061)),
                     ('895c42', (0, -.50, .70), (.77, .51, .044))]
            for s in (-1, 1):
                items.append(('8b7353', (s*.35, -.66, .345), (.041, .07, .69)))
        else:
            items = [('886145', (.125, -.548, .846), (.467, .316, .04)),
                     ('a37a54', (.125, -.643, .42), (.44, .059, .83))]
        centre = roots[len(roots)//2].inverted()
        set_piece("Reading ledge" if clip == "read" else "Table section", items, frames,
                  [w @ centre for w in roots])
    h = []
    for r in rows:
        y = r["root"][1]
        if clip in ("jump", "bound", "leap", "vault"):
            y = max(0, y - rows[0]["root"][1])
        elif clip == "climb":
            y -= rows[0]["root"][1]
        elif clip not in ("launch", "finish", "kick"):
            y = 0.
        h.append(y)
    deck = [level_frame(r) @ T((0, 0, -z)) for r, z in zip(rows, h)]
    place(floor_disk(shade), frames, deck)
    if field or clip in ("bike", "greet"):
        lane(clip, frames, rows, deck)
