"""The writing surface, chalk, paper notices and postcards."""

from math import cos, pi, sin
from random import Random

from classroom_wall.profiles import (
    _curve,
    _profile,
    _rounded,
    beech,
    black,
    blue,
    chrome,
    coral,
    edge,
    emerald,
    felt,
    green,
    indigo,
    ink,
    lemon,
    mist,
    mount,
    navy,
    paper,
    pastel,
    red,
    rose,
    shadow,
    sky,
    slate,
    vermilion,
    walnut,
    white,
    yellow,
)
from craft import Mesh
from mathutils import Vector


def _blackboard():
    board = Mesh()

    def profile(t):
        return _rounded(0, 2.235, 5.232 - 2 * t, 1.496 - 2 * t, 0.312 - t, 0.016, n=20)

    board.polygon(slate, profile(0.057), -0.084, 0.048)
    _profile(
        board,
        walnut,
        profile,
        [(0, -0.059), (0, 0.098), (0.006, 0.112), (0.075, 0.112), (0.081, 0.096), (0.081, -0.053)],
    )
    _profile(
        board,
        beech,
        profile,
        [(0.005, 0.109), (0.011, 0.121), (0.017, 0.124), (0.066, 0.124), (0.074, 0.116), (0.075, 0.11)],
    )
    _profile(
        board, edge, profile, [(0.072, 0.107), (0.075, 0.114), (0.081, 0.114), (0.086, 0.108), (0.086, 0.097)]
    )
    # Twenty-two lanes and the two dividing rules across the schedule.
    for i in range(-10, 11):
        x = i * 0.231
        board.box(pastel, x, -0.1085, 2.234, 0.014, 0.001, 1.339)
    for z in (2.508, 2.658):
        board.box(pastel, 0, -0.1091, z, 5.07, 0.001, 0.014)
    # Open chalk ledge with a grooved shoe and a rolled, slightly proud rim.
    board.box(walnut, 0, -0.172, 1.499, 5.283, 0.208, 0.057)
    board.box(beech, 0, -0.202, 1.533, 5.248, 0.151, 0.017)
    board.box(edge, 0, -0.272, 1.533, 5.272, 0.021, 0.054)
    for x in [-2.627, 2.627]:
        board.box(walnut, x, -0.202, 1.528, 0.032, 0.155, 0.068)
    for j in range(4):
        board.box(shadow, 0, -0.156 - 0.021 * j, 1.542, 5.219, 0.003, 0.002)
    return board


def _chalk():
    tools = Mesh()
    random = Random(121)
    for x, d, length, dy, tint in [
        (0.957, 0.184, 0.127, 0.011, coral),
        (1.319, 0.217, 0.14, 0.009, white),
        (1.482, 0.162, 0.051, -0.008, white),
        (1.187, 0.181, 0.094, 0.022, lemon),
    ]:
        a = Vector((x, -d, 1.553))
        b = Vector((x + length, -d + dy, 1.553))
        tools.rod(tint, a, b, 0.0108, 14, 0.0102)
        tools.ell(tint, *b, 0.003, 0.0101, 0.0101, 10)
    for i in range(166):
        x = random.uniform(0.785, 2.323) if i < 130 else random.uniform(-2.551, 0.72)
        d = random.uniform(0.141, 0.261)
        r = random.uniform(0.00055, 0.0032)
        # Motes settle on the ledge. Only the exposed facets are visible,
        # and there is no reason to bevel all six sides of every grain.
        rim = [(x + r * cos(a), -d + 0.79 * r * sin(a), 1.5416) for a in (0, 1.25, 2.51, 3.77, 5.03)]
        tools.add(
            white if i % 9 else coral, rim + [(x, -d, 1.5416 + r * 0.42)],
            [(j, (j + 1) % 5, 5) for j in range(5)], smooth=True,
        )
    for x, y in [(1.861, -0.203), (2.115, -0.198)]:
        tools.box(felt, x, y, 1.569, 0.224, 0.095, 0.054)
        tools.box(navy, x, y, 1.596, 0.214, 0.093, 0.015)
        tools.box(beech, x, y, 1.61, 0.208, 0.087, 0.012)
        # Arched cotton strap, with a pair of button-head rivets through the tape.
        strap = []
        for j in range(13):
            t = pi * j / 12
            strap.extend([(x + u, y + 0.051 * cos(t), 1.586 + 0.055 * sin(t)) for u in [-0.021, 0.021]])
        tools.add(navy, strap, [(i, i + 1, i + 3, i + 2) for i in range(0, 24, 2)], True)
        for side in (-1, 1):
            tools.ell(chrome, x, y + 0.051 * side, 1.588, 0.004, 0.002, 0.004, 7)
        for i in range(24):
            tools.rod(
                felt,
                (x - 0.104 + 0.009 * i, y - 0.047, 1.569),
                (x - 0.106 + 0.009 * i, y - 0.047, 1.546),
                0.0022,
                5,
            )
    return tools


def _notice(typeface, idx):
    """A curved page carries real printing following the paper, right into the curl."""
    colors = [lemon, paper, rose, mist, paper]
    magnets = [yellow, emerald, red, red, blue]
    copy = [
        (
            "図書委員会",
            "読書週間のお知らせ",
            "六月十日から十四日まで",
            "昼休みに図書室を開放します",
            "貸出は一人三冊までです",
            "返却はカウンターへ",
        ),
        (
            "美化当番",
            "教室の清掃について",
            "黒板と窓際の整理整頓",
            "机を並べて床を掃きます",
            "消灯と戸締まりを確認",
            "ご協力をお願いします",
        ),
        (
            "校内放送",
            "お昼の放送予定",
            "月曜日　今週の行事",
            "水曜日　音楽の時間",
            "金曜日　生徒会だより",
            "リクエスト募集中",
        ),
        (
            "練習日程",
            "芝コース使用予定",
            "火曜日　午前七時より",
            "木曜日　午後四時より",
            "準備運動を忘れずに",
            "雨天時は体育館に集合",
        ),
        ("校内行事予定",),
    ][idx]
    n = Mesh()
    w, h = (0.642, 0.781) if idx == 4 else (0.306, 0.384 if idx != 1 else 0.359)
    d = 0.006
    direction = -1 if idx in (0, 3) else 1

    def curl(u, v):
        a = 0.5 - v / h
        b = 0.5 + direction * u / w
        return (
            0.004 * a * a
            + 0.0023 * (0.6 + 0.4 * cos(4 * b)) * a
            + 0.0142 * max(0.0, a * b) ** 6
            + 0.0017 * (1 + sin(8 * b)) * a * a
        )

    cols, rows = 12, 18
    vs = []
    for j in range(rows + 1):
        z = h * (j / rows - 0.5)
        for i in range(cols + 1):
            x = w * (i / cols - 0.5)
            vs.append((x, -d - curl(x, z), z))
    faces = [
        (a, a + 1, a + cols + 2, a + cols + 1)
        for j in range(rows)
        for a in range(j * (cols + 1), j * (cols + 1) + cols)
    ]
    n.add(colors[idx], vs, faces, True)

    # Type on a lightly offset surface keeps ink clear of the triangulated paper.
    def write(t, x, z, width, material=ink):
        typeface.imprint(n, material, t, x, d + 0.00038, z, width, bend=curl)

    fs = w / 0.306
    h1 = h / 2 - 0.067 * fs
    write(copy[0], 0, h1, min(w * 0.74, len(copy[0]) * 0.028 * fs), green if idx % 2 else ink)

    def rule(x1, x2, z, colour=ink, weight=0.00059):
        path = [(x, -d - curl(x, z) - 0.00034, z) for x in (x1 + (x2 - x1) * i / 10 for i in range(11))]
        _curve(n, colour, path, weight, 5)

    rule(-w * 0.424, w * 0.424, h1 - 0.022 * fs, green if idx % 2 else ink, 0.001 * fs)
    rule(-w * 0.424, w * 0.424, -h / 2 + 0.026 * fs, green if idx % 2 else ink, 0.00059 * fs)

    if idx == 4:
        write("六月", -0.211, 0.168, 0.062, vermilion)
        write("行事", -0.025, 0.168, 0.065, ink)
        write("場所", 0.195, 0.168, 0.066, ink)
        rule(-0.27, 0.27, 0.135, green, 0.0016)
        dates = ["３日", "５日", "７日", "１０日", "１４日", "１７日", "２０日", "２４日", "２８日"]
        events = [
            "全校集会",
            "身体測定",
            "進路相談会",
            "読書週間開始",
            "放課後清掃",
            "学級委員会",
            "校内記録会",
            "避難訓練",
            "図書返却日",
        ]
        venues = ["講堂", "体育館", "各教室", "図書室", "各教室", "会議室", "練習場", "校庭", "図書室"]
        for j, (date, event, venue) in enumerate(zip(dates, events, venues, strict=True)):
            hh = 0.109 - j * 0.0457
            write(date, -0.207, hh, 0.022 * len(date), green)
            write(event, -0.019, hh, 0.025 * len(event))
            write(venue, 0.195, hh, 0.024 * len(venue))
            rule(-0.268, 0.268, hh - 0.022, mount, 0.00076)
    else:
        for j, row in enumerate(copy[1:]):
            line_y = h1 - 0.053 - 0.0355 * j
            width = min(0.81 * w, len(row) * (0.021 if j else 0.024))
            write(row, -w * 0.406 + width * 0.5, line_y, width, vermilion if j == 0 else ink)
        write("トレセン学園", 0.074, -h * 0.5 + 0.045, 0.098, green)
    for s in (-1, 1) if idx == 4 else (0,):
        x = s * 0.431 * w
        z = h * 0.5 - 0.023 * fs
        n.rod(black, (x, -0.001, z), (x, -0.017, z), 0.015 * fs, 12, flat_caps=True)
        # A turned enamel cap with a flat recessed button face.
        start = len(n.v)
        profile = [(0.011, 0.018), (0.021, 0.018), (0.026, 0.016), (0.029, 0.012), (0.028, 0.009)]
        n.turn(magnets[idx], 0, 0, [(d, radius * fs) for d, radius in profile], 16, flat_caps=True)
        n.v[start:] = [(x + u, -d, z + v) for u, v, d in n.v[start:]]
    return n


def _postcard(g, x, d, z, w, h, night=False):
    """An inlaid miniature view of the track at dawn, with hills and white rail."""
    g.box(blue if night else sky, x, -d, z, w, 0.001, h)
    g.rod(
        lemon,
        (x - w * 0.19, -d - 0.00051, z + h * 0.211),
        (x - w * 0.19, -d - 0.001, z + h * 0.211),
        0.138 * h,
        21,
    )
    for j, c in enumerate([indigo if night else blue, green]):
        pts = [(x - w * 0.5, z - h * 0.497), (x + w * 0.5, z - h * 0.497)]
        pts += [
            (
                x + w * (0.5 - i / 16),
                z + h * (0.04 - 0.096 * j + 0.094 * cos(i * 0.64 + j * 0.78) + 0.037 * cos(i * 1.78 + j)),
            )
            for i in range(17)
        ]
        g.polygon(c, pts, -d - 0.0014 - 0.00072 * j, 0.00071)
    for j, c in enumerate((edge, white)):
        path = [
            (
                x + w * (i / 14 - 0.5),
                -d - 0.003 - j * 0.0006,
                z + h * (-0.299 + 0.092 * (i / 14) ** 2 + 0.08 * j),
            )
            for i in range(15)
        ]
        _curve(g, c, path, (0.081 if not j else 0.013) * h, 5)
    for i in range(6):
        a = i / 6
        g.box(
            white,
            x + w * (a - 0.461),
            -d - 0.0037,
            z + h * (-0.261 + 0.092 * a * a),
            0.008 * w,
            0.0005,
            0.08 * h,
        )
