"""Meter-scale surface detail shared by the school, athletic grounds and town.

Preserve each original finish (including the directional veneers, individual
parquet species, tile joints and patinas). A shared node group adds the smaller
surface structure. All parameters used by the walk are stored on the material.
"""

import re
from collections import Counter

import bpy

WOOD, METAL, CLAY, STONE, CLOTH, LEATHER, GLAZE, PAPER, EARTH, LEAF, BARK = range(1, 12)
FAMILIES = {
    WOOD: "Timber • growth lines and pores",
    METAL: "Metal • directional satin",
    CLAY: "Fired clay • aggregate and pointing",
    STONE: "Stone • granular relief",
    CLOTH: "Woven fibre • warp and weft",
    LEATHER: "Leather • pebbled grain",
    GLAZE: "Glaze • fired surface",
    PAPER: "Paper • pulp",
    EARTH: "Ground • mottling and grit",
    LEAF: "Foliage • wax and chlorophyll",
    BARK: "Bark • cambium",
}
# Scale of the fine texture, modulation of albedo and roughness, relief (m).
PROFILES = {
    WOOD: (198, 1.04, 0.27, 0.00036),
    METAL: (510, 0.127, 0.20, 0.000028),
    CLAY: (114, 1.21, 0.29, 0.0035),
    STONE: (124, 0.28, 0.17, 0.00093),
    CLOTH: (480, 0.29, 0.17, 0.00028),
    LEATHER: (360, 0.23, 0.29, 0.00026),
    GLAZE: (127, 0.044, 0.098, 0.000055),
    PAPER: (704, 0.092, 0.16, 0.000049),
    EARTH: (81, 0.58, 0.21, 0.0028),
    LEAF: (43, 0.45, 0.26, 0.00036),
    BARK: (17, 0.70, 0.34, 0.0045),
}


def family(m, p):
    s = " ".join(m.name.casefold().split())
    if (
        any(n.type == "BSDF_TRANSPARENT" for n in m.node_tree.nodes)
        or p.inputs["Transmission Weight"].default_value
    ):
        return 0
    if "mirror" in s or "glazing" in s or "reflector" in s or "lily pond • deep" in s:
        return 0
    if "bark" in s or "maple branches" in s:
        return BARK
    if re.search(
        r"alley maple|aralia|foliage|zelkova|fronds|forest|ficus|leaf |leaves|tall grasses|climbing vine|city greens|garden • (evergreen|holly|pea|lime|spring)|new shoots|fresh herbs|leafy|laurel|ivy|indoor plants",
        s,
    ):
        return LEAF
    if (
        re.search(
            r"\b(oak|ash|fir boards|teak|maple|cherry|mahogany|cherrywood|cypress|bamboo|ply|sapwood|chestnut|walnut|cedar|parquet|beech|jarrah|birch|wood|boxwood|stiles|edge banding|waxed panel|turned posts|quarter-sawn bay|lamination line|split reed)\b",
            s,
        )
        and "cherry glaze" not in s
    ):
        return WOOD
    if re.search(r"brick|terracotta|baked clay|roof • voussoirs", s):
        return CLAY
    if re.search(r"leather|calfskin|vinyl|upholstery piping", s):
        return LEATHER
    if (
        re.search(
            r"wool|wov(en|e)|satin ribbon|silk|cloth|felt|cotton|linen|flax|velour|velvet|brocade|curtain|carpet|rug |canvas|voile|mohair|drapes|tiebacks|textile|twill|webbing|upholstery|coverlet|damask|thread|binding[s]? •|moquette|poplin|tweed|matting|eraser nap|bound hem|ribbon|piping|hemp|ottomans",
            s,
        )
        and "foil" not in s
    ):
        return CLOTH
    if re.search(
        r"lawn|turf|grass|rye|asphalt|cinder|sand$|earth|gravel|ochre fines|tarmac|potting mix|peat|clover|loam|roughcast|road • aggregate|fescue",
        s,
    ):
        return EARTH
    if re.search(
        r"plaster|travertine|limestone|stone|granite|porphyry|kerb|marble|sett |footpaths|tufa|basalt|boulder|concrete|coping|clay border|flags|slab|ashlar|mort(ar|er)|walkway|paving|plinth|limewash|celadon wall|piazza|concourse|wall •|slate after|chalkboard",
        s,
    ):
        return STONE
    if re.search(r"paper|pages|board stock|stationery|grey stock|slipcases|archive", s):
        return PAPER
    if re.search(
        r"porcelain|enamel|ceramic|lacquer|bone china|glaze|tile|mosaic|urushi|celadon|piano black|bake(lite)?\b|cupboard|milk glass",
        s,
    ):
        return GLAZE
    if p.inputs["Metallic"].default_value >= 0.4 or re.search(
        r"steel|brass|stainless|copper|nickel|zinc|gilt|bronze|gilding|alloy|aluminium|gunmetal|silver|iron\b|tin\b|metal|chrome|brightwork|railings|lock barrel|foi[l]",
        s,
    ):
        return METAL
    return 0


class Surface:
    """Small, reusable shader graphs. One graph per type of surface."""

    def __init__(self, name, inputs, outputs):
        self.tree = bpy.data.node_groups.new(name, "ShaderNodeTree")
        for kind, sockets in (("INPUT", inputs), ("OUTPUT", outputs)):
            for label, typ in sockets.items():
                self.tree.interface.new_socket(
                    name=label, in_out=kind, socket_type="NodeSocket" + typ
                )
        self.link = self.tree.links.new
        self.src = self.node("NodeGroupInput", -2080, 550).outputs
        self.dest = self.node("NodeGroupOutput", 1440, 370).inputs

    def node(self, name, x, y, label=""):
        node = self.tree.nodes.new(
            name if name.startswith("Node") else "ShaderNode" + name
        )
        node.location = (x, y)
        node.label = label
        return node

    def feed(self, value, socket):
        if isinstance(value, bpy.types.NodeSocket):
            self.link(value, socket)
        else:
            socket.default_value = value

    def op(self, kind, a, b, x, y, vector=False):
        op = self.node("VectorMath" if vector else "Math", x, y)
        op.operation = kind
        self.feed(a, op.inputs[0])
        self.feed(b, op.inputs[1])
        return op.outputs[1 if kind == "DOT_PRODUCT" else 0]

    def vec(self, *args):
        return self.op(*args, vector=True)

    def noise(self, pos, scale, x, y, detail=2, distortion=0, label=""):
        noise = self.node("TexNoise", x, y, label)
        self.link(pos, noise.inputs[0])
        for k, v in [
            ("Scale", scale),
            ("Detail", detail),
            ("Distortion", distortion),
            ("Roughness", 0.57),
        ]:
            self.feed(v, noise.inputs[k])
        return noise.outputs["Fac"]

    def mix(self, t, a, b, x, y):
        mix = self.node("MixRGB", x, y)
        for i, v in enumerate([t, a, b]):
            self.feed(v, mix.inputs[i])
        return mix.outputs[0]


def make_group(kind):
    s = Surface(
        FAMILIES[kind],
        {
            "Original": "Color",
            "Roughness": "Float",
            "Normal": "Vector",
            "Direction": "Vector",
            "Scale": "Float",
            "Colour variation": "Float",
            "Tooth": "Float",
            "Depth": "Float",
            "Joint": "Float",
        },
        {
            "Tint": "Color",
            "Roughness": "Float",
            "Normal": "Vector",
            "Tangent": "Vector",
        },
    )
    src = s.src
    p = s.node("TexCoord", -2080, -25).outputs["Object"]
    xyz = s.node("ObjectInfo", -2080, -420).outputs["Random"]
    p = s.vec("ADD", p, xyz, -1850, -30)
    if kind in (WOOD, METAL, BARK):
        speed = {WOOD: 0.026, METAL: 0.018, BARK: 0.136}[kind]
        along = s.vec("MULTIPLY", src["Direction"], (speed - 1,) * 3, -1730, 534)
        scale = s.vec("ADD", along, (1, 1, 1), -1515, 534)
        tangent = s.node("VectorTransform", 916, -580)
        tangent.vector_type = "VECTOR"
        tangent.convert_from = "OBJECT"
        tangent.convert_to = "WORLD"
        s.link(src["Direction"], tangent.inputs[0])
        s.link(tangent.outputs[0], s.dest["Tangent"])
        if kind != METAL:
            warp = s.noise(p, 3.8, -1640, -300, 3, 0.22, "Wandering grain")
            bend = s.vec("MULTIPLY", warp, (0.037, 0.026, 0.029), -1420, -230)
            p = s.vec("ADD", p, bend, -1195, 50)
        p = s.vec("MULTIPLY", p, scale, -972, 142)
    fine = s.noise(
        p,
        src["Scale"],
        -725,
        -184,
        2,
        0.16 if kind == LEATHER else 0,
        "Small surface features",
    )
    if kind == CLOTH:
        # Crossed threads. The third component keeps hanging folds readable.
        u = s.vec("DOT_PRODUCT", p, (1, 0.036, 0.747), -1175, 641)
        v = s.vec("DOT_PRODUCT", p, (-0.03, 1, -0.861), -1175, 416)
        repeat = s.op("MULTIPLY", src["Scale"], 6.283185, -1175, 187)
        warp = s.op("SINE", s.op("MULTIPLY", u, repeat, -939, 668), 0, -722, 668)
        weft = s.op("SINE", s.op("MULTIPLY", v, repeat, -939, 443), 0, -722, 443)
        thread = s.op("MULTIPLY", warp, weft, -491, 653)
        wool = s.op("ADD", s.op("MULTIPLY", thread, 0.25, -280, 654), 0.5, -69, 654)
        detail = s.mix(0.51, fine, wool, 118, 649)
        grain = fine
    else:
        freq = {
            WOOD: 19,
            METAL: 63,
            CLAY: 5.7,
            STONE: 8.1,
            EARTH: 0.59,
            LEAF: 7.2,
            BARK: 3.8,
        }.get(kind, 46)
        large = s.noise(p, freq, -712, 333, 3, 0.08, "Larger variations")
        if kind == WOOD:
            growth = s.node("ValToRGB", -439, 452, "Latewood")
            r = growth.color_ramp
            for i, (k, t) in enumerate(
                [
                    (0.22, 0.16),
                    (0.403, 0.66),
                    (0.452, 0.31),
                    (0.52, 0.645),
                    (0.623, 0.43),
                    (0.731, 0.81),
                ]
            ):
                e = r.elements[i] if i < 2 else r.elements.new(k)
                e.position = k
                e.color = (t, t, t, 1)
            s.link(large, growth.inputs[0])
            # The transverse coordinate along a sawn plank follows the
            # fibres, including the local bend around the denser latewood.
            grain_axis = s.vec("DOT_PRODUCT", p, (0.77, 1.0, 0.62), -467, 986)
            knots = s.op("MULTIPLY", large, 11.89, -462, 786)
            phase = s.op("MULTIPLY", grain_axis, 384, -253, 997)
            wave = s.op("SINE", s.op("ADD", phase, knots, -47, 945), 0, 171, 931)
            raised = s.op("ADD", s.op("MULTIPLY", wave, 0.48, 378, 912), 0.5, 582, 883)
            large = s.mix(0.226, growth.outputs[0], raised, -117, 702)
        elif kind == CLAY:
            # Pitted kiln skins. The speckle is independent of the mortar mask.
            pores = s.node("ValToRGB", -475, -515, "Sand inclusions and pits")
            cr = pores.color_ramp
            for i, (t, intensity) in enumerate(
                (
                    (0.23, 0.04),
                    (0.368, 0.348),
                    (0.518, 0.52),
                    (0.654, 0.613),
                    (0.732, 0.935),
                )
            ):
                e = cr.elements[i] if i < 2 else cr.elements.new(t)
                e.position = t
                e.color = (intensity, intensity, intensity, 1)
            s.link(fine, pores.inputs[0])
            fine = pores.outputs[0]
        grain = s.mix(0.44, large, fine, -134, 365)
        detail = fine
    delta = s.op("SUBTRACT", grain, 0.5, 318, 623)
    mod = s.op(
        "ADD", s.op("MULTIPLY", delta, src["Colour variation"], 522, 630), 1.0, 744, 628
    )
    rgb = s.vec("MULTIPLY", src["Original"], mod, 975, 640)
    s.link(rgb, s.dest["Tint"])
    r = s.op("MULTIPLY", delta, src["Tooth"], 525, 373)
    rough = s.op("SUBTRACT", src["Roughness"], r, 745, 373)
    if kind in (CLAY, STONE, GLAZE):
        rough = s.op(
            "ADD", rough, s.op("MULTIPLY", src["Joint"], 0.15, 750, 164), 964, 381
        )
    s.link(rough, s.dest["Roughness"])
    b = s.node("Bump", 967, 97, "Microrelief • metres")
    b.inputs["Strength"].default_value = 0.46
    s.link(src["Depth"], b.inputs["Distance"])
    s.link(detail, b.inputs["Height"])
    s.link(src["Normal"], b.inputs["Normal"])
    s.link(b.outputs[0], s.dest["Normal"])
    return s.tree


def direction(m, kind):
    if kind == BARK or any(
        w in m.name
        for w in (
            "upright",
            "stiles",
            "posts",
            "oak sill",
            "bamboo",
            "Iron railing",
            "standing seams",
            "stainless pole",
        )
    ):
        return 2
    # Reuse the exact grain axes set by the cabinet maker, wherever available.
    for node in m.node_tree.nodes:
        if node.type == "VECT_MATH" and node.operation == "MULTIPLY":
            v = node.inputs[1].default_value
            if min(v) > 0 and max(v) > 3 * min(v):
                return min(range(3), key=v.__getitem__)
    return 1 if "Boardwalk" in m.name or "Jarrah" in m.name else 0


def finish(m, p, kind, groups):
    tree = m.node_tree
    link = tree.links.new
    axis = direction(m, kind)
    profile = list(PROFILES[kind])
    label = m.name.casefold()
    if kind == WOOD:
        if any(n.type == "MAP_RANGE" for n in tree.nodes):
            profile[1] = 0.455
            profile[3] = 0.00013
        p.inputs["Coat Weight"].default_value = max(
            0.16, p.inputs["Coat Weight"].default_value
        )
        p.inputs["Coat Roughness"].default_value = 0.28
        if "oiled" in label or "honey oak" in label or "ash" in label:
            profile[1] *= 1.18
    elif kind == METAL:
        if (
            any(
                t in label
                for t in (
                    "steel",
                    "nickel",
                    "alloy",
                    "stainless",
                    "aluminium",
                    "bronze",
                    "brass",
                    "brushed",
                    "polished",
                    "gilt",
                    "gilding",
                )
            )
            and "powder" not in label
        ):
            p.inputs["Metallic"].default_value = max(
                p.inputs["Metallic"].default_value, 0.84
            )
        p.inputs["Anisotropic"].default_value = (
            0.39
            if "brushed" in label or "nickel" in label or "steel" in label
            else 0.19
        )
        if "polished" in label or "burnished" in label:
            profile[2] = 0.085
    elif kind == CLOTH:
        p.inputs["Sheen Weight"].default_value = max(
            0.22, p.inputs["Sheen Weight"].default_value
        )
        p.inputs["Sheen Roughness"].default_value = 0.65
    elif kind == GLAZE:
        p.inputs["Coat Weight"].default_value = max(
            p.inputs["Coat Weight"].default_value, 0.23
        )
        p.inputs["Coat Roughness"].default_value = 0.16
    elif kind == CLAY:
        p.inputs["Roughness"].default_value = 0.77
    elif kind == STONE and ("plaster" in label or "marble" in label):
        profile[1] = 0.12
        profile[3] = 0.00024
    elif kind == EARTH and any(t in label for t in ("turf", "lawn", "grass", "rye")):
        profile[1] = 0.93
    # Recess the bed joint. The brick node outputs one in the mortar.
    brick = next((n for n in tree.nodes if n.type == "TEX_BRICK"), None)
    if brick and kind == CLAY:
        for n in tree.nodes:
            if n.type == "BUMP":
                n.inputs["Distance"].default_value = 0.0067
                n.inputs["Strength"].default_value = 0.64
                n.invert = True
        brick.inputs["Mortar Smooth"].default_value = 0.76
        # Neither the edges nor the pointing are perfectly ruled. A continuous
        # displacement across each wall keeps the bond while softening the arris.
        if brick.inputs["Vector"].is_linked:
            coords = brick.inputs["Vector"].links[0].from_socket
            jiggle = Surface(
                "Brickwork • struck edges", {"Point": "Vector"}, {"Point": "Vector"}
            )
            tex = jiggle.node("TexNoise", -1240, 0)
            tex.inputs["Scale"].default_value = 73
            tex.inputs["Detail"].default_value = 3.4
            jiggle.link(jiggle.src["Point"], tex.inputs[0])
            jitter = jiggle.vec(
                "MULTIPLY", tex.outputs["Color"], (0.008, 0.008, 0.0), -918, 0
            )
            offset = jiggle.vec("ADD", jiggle.src["Point"], jitter, -640, 212)
            jiggle.link(offset, jiggle.dest["Point"])
            distort = tree.nodes.new("ShaderNodeGroup")
            distort.node_tree = jiggle.tree
            distort.location = (brick.location.x - 202, brick.location.y + 211)
            link(coords, distort.inputs[0])
            link(distort.outputs[0], brick.inputs[0])
    if kind not in groups:
        groups[kind] = make_group(kind)
    node = tree.nodes.new("ShaderNodeGroup")
    node.node_tree = groups[kind]
    node.width = 214
    for n in tree.nodes:
        if n != node:
            n.location.x += 320
    node.location = (p.location.x - 289, p.location.y)
    for target, source, result in (
        ("Base Color", "Original", "Tint"),
        ("Roughness", "Roughness", "Roughness"),
        ("Normal", "Normal", "Normal"),
    ):
        inp = p.inputs[target]
        if inp.is_linked:
            old = inp.links[0].from_socket
            # The original procedural texture remains independently editable.
            if old.node.location.x > node.location.x - 213:
                old.node.location.x = node.location.x - 247
            link(old, node.inputs[source])
        elif source == "Normal":
            normal = tree.nodes.new("ShaderNodeNewGeometry")
            normal.location = (node.location.x - 245, node.location.y - 530)
            normal.label = "Local finish normal"
            normal.hide = True
            link(normal.outputs["Normal"], node.inputs[source])
        else:
            node.inputs[source].default_value = inp.default_value
        link(node.outputs[result], inp)
    if kind == METAL:
        link(node.outputs["Tangent"], p.inputs["Tangent"])
    if brick:
        link(brick.outputs["Fac"], node.inputs["Joint"])
    node.inputs["Direction"].default_value = tuple(int(k == axis) for k in range(3))
    for key, value in zip(("Scale", "Colour variation", "Tooth", "Depth"), profile):
        node.inputs[key].default_value = value
    m["surface_family"] = kind
    m["fibre_axis"] = axis
    m["surface_profile"] = profile


def apply():
    groups = {}
    count = Counter()
    for m in bpy.data.materials:
        if not m.node_tree:
            continue
        p = m.node_tree.nodes.get("Principled BSDF")
        if not p:
            continue
        kind = family(m, p)
        if kind:
            finish(m, p, kind, groups)
            count[kind] += 1
    print("Detailed surfaces", {FAMILIES[k]: v for k, v in count.items()}, flush=True)
