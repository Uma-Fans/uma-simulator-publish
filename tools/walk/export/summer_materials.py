"""Map Tracen's finishes to scan layers and site-specific daylight effects."""

import argparse
import csv
import json
import sys
from pathlib import Path

import numpy as np
from lighting.campus_stream import header

SCANS = {
    name: spec
    for name, spec in json.loads(Path(__file__).with_name("polyhaven.json").read_text()).items()
    if spec["width_mm"]
}
LAYERS = list(SCANS)
# Values shared with summer_surfaces.gdshaderinc.
(PLAIN, STONE, MASONRY, PAVING, ROAD, LAWN, EARTH, TIMBER, BARK, LEAF, BLADE, SHORE, ROOF, WINDOW, PAINT) = (
    range(15)
)


def scan(name, family):
    """Scan, shading class, albedo variation, normal strength, linear pigment scale."""
    if name.startswith(
        (
            "Lanes • Glazing",
            "Horizon • Living room windows",
            "Horizon • Reflective glazing",
            "Horizon • Station • blue glazing",
            "Dorm   •   reflected sky",
        )
    ):
        return None, WINDOW, 0, 0, 0.47
    if name in ("Horizon • Road paint", "Enamel • pearl"):
        # The enamel also appears above road level on unweathered fittings.
        return "asphalt_02", PAINT, 0.45, 0.53, 0.76
    if family == 11:
        return "japanese_zelkova_bark", BARK, 0.76, 0.95, 0.72
    # South's clover is an individual garden leaf, unlike the turf in
    # Athletics. The plaster and grass family names alone are ambiguous.
    if (
        name == "Garden • clover"
        or name.startswith("Lanes • Garden leaf")
        or (family == 10 and not any(s in name for s in ("ottomans", "Leaf green pin", "Café • fresh herbs")))
    ):
        return None, LEAF, 0, 0, 0.68
    if family == 1:
        return "wood_table_001", TIMBER, 0.54, 0.45, 0.88
    if any(s in name for s in ("Avenue • Lawn • blade", "Athletics • Rye •", "Soft fescue")):
        return None, BLADE, 0, 0, 0.63
    if any(s in name for s in ("Asphalt", "tarmac", "Road • aggregate")):
        return "asphalt_02", ROAD, 0.84, 0.8, 0.49
    if any(s in name for s in ("granite sand", "River sand", "Harrowed earth", "Inner cinder")):
        return "sand_01", EARTH, 0.82, 0.65, 0.75
    if "granite chips" in name:
        return "sandy_gravel", EARTH, 0.86, 0.75, 0.72
    if "ochre fines" in name or "pebbled path" in name:
        return "stadium_limestone_gravel_floor", EARTH, 0.88, 0.67, 0.75
    if any(s in name for s in ("potting mix", "peat", "Loam •")):
        return "park_dirt", EARTH, 0.85, 0.9, 0.84
    if "roughcast" in name or "plaster" in name or "Limewash" in name:
        return "white_plaster_02", STONE, 0.36, 0.40, 0.88
    if family == 9:
        return "leafy_grass", LAWN, 0.78, 0.65, 0.65
    if name.startswith(("Lily pond • basalt", "Lily pond • tufa", "Dry garden • boulder")):
        return "mossy_rock", SHORE, 0.87, 0.86, 0.79
    if name.startswith(("Avenue • Gate • brick", "Roof • voussoirs")):
        # Here every brick already exists as a cut solid with modelled mortar.
        return "rock_surface", STONE, 0.46, 0.37, 0.81
    if name == "School • honey brick":
        return "red_brick_03", MASONRY, 0.75, 0.70, 0.75
    if name in ("Lanes • Amber brick", "Lanes • Buff brick"):
        return "yellow_brick", MASONRY, 0.68, 0.62, 0.81
    if "Wall • English red" in name or (family == 3 and "brick" in name):
        return "red_bricks_04", MASONRY, 0.78, 0.72, 0.76
    if "zinc" in name.lower() or "Ridge tiles" in name or "weathered copper" in name:
        return "smooth_concrete_floor", ROOF, 0.29, 0.12, 0.88
    if name.startswith(("Avenue • Limestone • slab", "Avenue • Walkway", "Court • staggered", "Roof walk")):
        return "smooth_concrete_floor", PAVING, 0.66, 0.53, 0.63
    if name.startswith(
        ("Avenue • Forecourt", "Horizon • Footpaths", "Athletics • Concourse", "Garden • dressed")
    ):
        return "gravel_concrete_04", PAVING, 0.61, 0.53, 0.71
    if name.startswith("Town   /   Slate flags"):
        return "granite_tile_04", PAVING, 0.71, 0.56, 0.78
    if name.startswith(("Square granite flags", "Town   /   Sienna")):
        return "square_concrete_pavers", PAVING, 0.65, 0.58, 0.74
    if family in (3, 4) and not any(
        s in name for s in ("Chalkboard", "slate after", "stone fruit", "Chess •", "tiles", "Acrylic")
    ):
        if any(s in name for s in ("granite", "cast stone", "bush-hammered")):
            return "rock_surface", STONE, 0.51, 0.38, 0.81
        return "rough_concrete", STONE, 0.49, 0.31, 0.80
    return None, PLAIN, 0, 0, 1.0


def profiles(names, table):
    # The original 272 columns (including all ramp samples) stay byte-identical.
    columns = np.zeros((len(names), 2, 4), np.float32)
    for i, (name, row) in enumerate(zip(names, table)):
        tile, kind, variation, bump, pigment = scan(name, int(row[13, 0]))
        if tile:
            columns[i, 0] = (LAYERS.index(tile), 1000 / SCANS[tile]["width_mm"], variation, bump)
        colour = row[0, :3]
        if row[4, 0] in (1, 3):
            colour = row[144, :3]
        if row[4, 0] == 2:
            colour = (colour + row[8, :3]) * 0.5
        columns[i, 1] = [kind, *(colour * pigment)]
    return np.concatenate((table, columns), axis=1)


def _garden_uv(label, points, kinds):
    """Read the original loop grids before mesh_detail merges shared corners.

    A negative UV2.x marks the individual organ. Keep a separate band per
    shape, with a signed distance across the rib and UV2.y from base to tip.
    """
    roses = label.startswith(("Climbing roses", "Flowering drift"))
    palm = label.startswith(("Kentia palm", "Terracotta jardinière"))
    if (
        not roses
        and not palm
        and not label.startswith(
            (
                "Plant nursery",
                "Propagation",
                "Glazed tub",
                "Iris border",
                "Summer bedding",
                "Rushes and bulrushes",
            )
        )
    ):
        return None
    result = np.zeros((len(points), 2), np.float32)
    # The two quads in south.blade share root, rib and tip. Matching their
    # actual positions keeps the neighbouring stems and pollen heads intact.
    size = 8 if roses else 48
    starts = np.arange(len(points) - size + 1)

    def same(a, b):
        return np.all(points[starts + a] == points[starts + b], axis=1)

    if roses:
        starts = starts[same(0, 4) & same(3, 5) & same(2, 6)]
        xy = np.array([[0, 0], [-1, 0.52], [0, 1], [0, 0.52], [1, 0.52]])
        strip = xy[[0, 1, 2, 3, 0, 3, 2, 4]]
        band = np.where(kinds[starts] == LEAF, -8, -11)
    else:
        # arboretum.leaf has two quads across each of six segments. Check
        # the centre and both edges of every ring, including the last tip.
        for i in range(0, size, 8):
            starts = starts[same(i + 3, i + 4) & same(i + 2, i + 5)]
            if i:
                starts = starts[same(i - 7, i) & same(i - 6, i + 3) & same(i - 2, i + 7)]
        t = np.linspace(0, 1, 7)
        width = (0.034 + np.sin(t * np.pi) ** 0.68) / 1.034
        grid = np.column_stack((np.outer(width, [-1, 0, 1]).ravel(), t.repeat(3)))
        corners = np.array([3 * i + j for i in range(6) for j in (0, 1)])
        strip = grid[corners[:, None] + [0, 3, 4, 1]].reshape(-1, 2)
        # Even the smallest potted leaf spans over 10 cm. The largest
        # terrestrial flower has petals under 9 cm long.
        length = np.linalg.norm(points[starts + 42] - points[starts + 3], axis=1)
        band = np.where(length < 0.095, -5, -14 if palm else -2)
    if not len(starts) or np.any(np.diff(starts) < size):
        raise ValueError(f"Check leaf and petal topology in {label}")
    indices = starts[:, None] + np.arange(size)
    result[indices] = strip
    result[indices, 0] += band[:, None]
    return result


def vegetation_uv(label, points, uv, faces, table):
    """UV2 is reserved for roots, stems and blade coordinates, separate from UV water IDs."""
    kinds = table[uv[:, 0].astype(np.int32), 273, 0]
    if not np.any((kinds == LEAF) | (kinds == BLADE)):
        return np.empty((0, 2), np.float32)
    garden = _garden_uv(label, points, kinds)
    if garden is not None:
        return garden
    result = np.zeros_like(uv)
    result[kinds == BLADE, 0] = 1.0
    if np.all(kinds == BLADE):
        # The verge and track each use one triangle per blade. The court
        # uses a bent quad and a triangle. Encode a lateral offset from the
        # midrib so that the game can taper a broad blade at eye distance.
        bent = label.startswith("Fine grass")
        blades = faces.reshape(-1, 9 if bent else 3)
        xyz = points[blades]
        y = xyz[..., 1]
        midrib = np.zeros_like(xyz[..., [0, 2]])
        base = y == y.min(1)[:, None]
        tip = y == y.max(1)[:, None]
        for section in (base, ~(base | tip)) if bent else (base,):
            p = xyz[..., [0, 2]]
            a = np.where(section[..., None], p, np.inf).min(1)
            b = np.where(section[..., None], p, -np.inf).max(1)
            midrib[section] = (p - ((a + b) * 0.5)[:, None])[section]
        if not np.isfinite(midrib).all() or np.abs(midrib).max() > 0.011:
            raise ValueError(f"Check grass topology of {label}")
        result[blades] = [1.0, 0.5] + midrib
        return result
    if label.startswith("Lotus and water lilies"):
        # Each of the nine pad fans in arboretum.pads carries its own radial
        # coordinates. Reuse those centres for the flowers and stamens.
        fans = faces[kinds[faces[:, 0]] == LEAF].reshape(9, 28, 3)
        centers = points[fans[:, 0, 2]][:, [0, 2]]
        if not np.allclose(points[fans[:, :, 2]][:, :, [0, 2]], centers[:, None]):
            raise ValueError(f"Check lily topology in {label}")
        for center, fan in zip(centers, fans):
            relative = points[fan.ravel()][:, [0, 2]] - center
            radius = np.linalg.norm(relative, axis=1).max()
            result[fan.ravel()] = relative / radius + [8.0, 0.0]
        flowers = kinds != LEAF
        delta = points[flowers][:, None, [0, 2]] - centers
        closest = np.linalg.norm(delta, axis=2).argmin(1)
        result[flowers] = delta[np.arange(len(closest)), closest] + [11.0, 0.0]
        return result
    coords = np.array([[4.0, 0], [4.0, 0.5], [3.0, 0.5], [5.0, 0.5], [4.0, 1.0]])
    if label.startswith(("Zelkova", "Hedge • clipped box")):
        result[kinds == BARK, 0] = 2.0
        leaves = faces[kinds[faces[:, 0]] == LEAF]
        # garden.blade uses four triangles for folded leaves, one quad for grove leaves.
        if len(leaves) in (115200, 8624):
            corners = [[1, 2, 0], [4, 2, 1], [3, 1, 0], [3, 4, 1]]
        elif len(leaves) == 18720:
            corners = [[4, 2, 0], [3, 4, 0]]
        else:
            raise ValueError(f"Check blade topology of {label}: {len(leaves)} triangles")
        result[leaves.reshape(-1, len(corners), 3)] = coords[corners]
        # Add 2 to the second coordinate for fixed shrubs. Keep the original
        # blade coordinates for alpha cutouts and the first coordinate for LOD.
        if label.startswith("Hedge • clipped box"):
            result[result[:, 0] > 0, 1] += 2.0
    elif label.startswith(("Garden lane", "Residential block")):
        # horizon.roadside_tree mixes quads with the solid shaded crown
        # and the houses. A pair of triangles belonging to one Blender
        # quad shares two loop indices before the corner remap.
        result[kinds == LEAF, 0] = 6.0
        a, b = faces[:-1], faces[1:]
        blades = (kinds[a[:, 0]] == LEAF) & (a[:, 0] == b[:, 1]) & (a[:, 2] == b[:, 2])
        result[a[blades]] = coords[[4, 2, 0]]
        result[b[blades]] = coords[[3, 4, 0]]
        # These batches contain clipped shrubs below 1.65 m and street
        # tree crowns above 2 m. Keep the split local to those batches.
        shrubs = (kinds == LEAF) & (points[:, 1] < 1.75)
        if np.any(np.ptp(shrubs[faces].astype(np.int8), axis=1)):
            raise ValueError(f"Shrub boundary crosses a triangle in {label}")
        result[shrubs, 1] += 2.0
    # Green materials also occur in lunches, desk accessories, printed signs
    # and interior furnishings. Only outdoor planting receives a wind stream.
    elif (
        label.startswith(
            (
                "Garden   /",
                "Wisteria",
                "Sideline tufts",
                "Cottage border",
                "Pocket woodland",
                "Town   /   Summer Maple",
                "Grove   /   green bamboo",
                "Trained black pine",
                "Station quarter",
                "Foliage tray",
            )
        )
        or " /   Garden   / " in label
    ):
        result[kinds == LEAF, 0] = 6.0
        if label.startswith(("Garden   /   mixed herbs and flowers", "Station quarter")) or (
            " /   Garden   /   benches, stone borders" in label
        ):
            result[kinds == LEAF, 1] += 2.0
    return result if np.any(result[:, 0]) else np.empty((0, 2), np.float32)


def inventory(campus, output):
    """Describe the exported rows and flag a stale table before publishing it."""
    with campus.open("rb") as source:
        names, table, _ = header(source)
    if not np.array_equal(table, profiles(names, table[:, :272])):
        raise ValueError("Material assignments changed. Export the campus again.")
    classes = (
        "original",
        "stone",
        "masonry",
        "paving",
        "road",
        "lawn",
        "earth",
        "timber",
        "bark",
        "leaf",
        "blade",
        "shore",
        "roof",
        "window",
        "paint",
    )
    writer = csv.writer(output, lineterminator="\n")
    writer.writerow(("id", "material", "finish", "poly_haven", "width_mm", "variation", "normal_strength"))
    for index, (name, row) in enumerate(zip(names, table)):
        layer, frequency, variation, strength = row[272]
        tile = LAYERS[int(layer)] if frequency else ""
        width = SCANS[tile]["width_mm"] if tile else ""
        writer.writerow(
            (index, name, classes[int(row[273, 0])], tile, width, f"{variation:g}", f"{strength:g}")
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Write the exported campus material inventory as CSV.")
    parser.add_argument("campus", type=Path)
    inventory(parser.parse_args().campus, sys.stdout)
