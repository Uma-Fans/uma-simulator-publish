"""Bake a 3D daylight field and a higher-resolution plan of ground contacts."""

import argparse
import hashlib
import io
import json
import struct
import subprocess
from pathlib import Path

import numpy as np
from campus_stream import header, opaque_surfaces
from scipy import ndimage

HERE = Path(__file__).resolve().parent
DOORS = HERE.parents[3] / "game/main/campus/doors/panel_index.json"
PACKAGE = "https://github.com/RenderKit/embree/releases/download/v4.4.1/embree-4.4.1.arm64.macosx.zip"
DIGEST = "12236c79f37e98224582f7fa9e113160b3d4eb5eb5f24846a96faf05e32a5562"


def compile_baker(directory):
    # Pinned Apple Silicon SDK, unpacked in the private build directory only.
    archive = directory / "embree.zip"
    if not archive.exists():
        subprocess.run(["curl", "-fSL", "--retry", "3", PACKAGE, "-o", archive], check=True)
    if hashlib.sha256(archive.read_bytes()).hexdigest() != DIGEST:
        raise ValueError(f"Incorrect Embree 4.4.1 checksum for {archive}")
    sdk = directory / "embree"
    subprocess.run(["unzip", "-qo", archive, "include/*", "lib/*.dylib", "-d", sdk], check=True)
    program = directory / "bake_light"
    subprocess.run(
        [
            "clang++",
            "-Wall",
            "-std=c++17",
            "-O3",
            "-I",
            sdk / "include",
            "-L",
            sdk / "lib",
            "-Xlinker",
            "-rpath",
            "-Xlinker",
            sdk / "lib",
            "-lembree4",
            HERE / "bake_light.cpp",
            "-o",
            program,
        ],
        check=True,
    )
    return program


def send(out, values, dtype=np.float32):
    out.write(struct.pack("<I", len(values)))
    out.write(np.asarray(values, dtype=dtype).tobytes())


def ground_type(name):
    if any(
        k in name for k in ("Lawn •", "Front lawn", "Public lawn", "Tree pit", "Athletics • Clover", "Loam •")
    ):
        return 1
    if name in ("Road • aggregate", "Town   /   Asphalt"):
        return 2
    if any(
        k in name
        for k in (
            "Limestone • slab",
            "Walkway • lime",
            "Court • staggered",
            "Square granite flags",
            "Forecourt • sett",
        )
    ):
        return 3
    if name.startswith("Avenue • Zelkova • fissured"):
        return 4
    return 0


def sliding_seat(name):
    # Keep the seat_path.gd families out of the stationary ground survey.
    return (
        name == "Seat"
        or name.endswith("Bentwood chair")
        or name.startswith(
            (
                "Administration   /   chair",
                "Garden   /   bistro chair",
                "Clerk   /   bentwood chair",
                "Reader’s chair",
                "Ash chair",
                "Seat   /   curved ash",
                "Counter   /   swivel stool",
            )
        )
    )


def upload(source, out):
    names, table, lights = header(source)
    (sun,) = [l for l in lights if l["kind"] == "SUN"]
    send(out, [-np.array(sun["direction"])])
    send(
        out,
        [
            l["position"]
            + l["direction"]
            + l["color"]
            + [l["power"], l["size"] if l["kind"] == "AREA" else -1]
            for l in lights
            if l["kind"] != "SUN"
        ],
    )
    reflectance = np.where(table[:, 4, :1] == 1, table[:, 144, :3], table[:, 0, :3])
    send(out, np.minimum(reflectance * 0.8, 0.72))
    send(out, [ground_type(name) for name in names], np.uint8)

    hosts = {name: record for record in json.loads(DOORS.read_text())["hosts"] for name in record["names"]}
    trees, props, bounds = [], [], []
    for labels, transforms, v, uv, faces in opaque_surfaces(source):
        if labels[0].startswith("Zelkova"):
            trees.extend(transforms[:, 3, [0, 2]])
        # Wind-blown grass would obscure the ground survey of the tree pits.
        if labels[0].startswith(("City bicycle", "Commuter", "Soccer ball", "Verge • summer grass")):
            continue
        # Avoid permanent shadows in doorways and other moving panels.
        if host := hosts.get(labels[0]):
            mask = np.ones(len(faces), bool)
            for leaf in [l for _, group in host["groups"] for l in group] + host["inserts"]:
                for start, count in np.asarray(leaf["faces"][0], int).reshape(-1, 2):
                    mask[start : start + count] = False
            faces = faces[mask]
        if len(faces):
            # Sheltered props still receive contact shadows. Skip the sun
            # depth pass only inside a conservatively expanded volume.
            if not host and len(faces) > 90 and not labels[0].startswith(("Zelkova", "Hedge")):
                lo, hi = v.min(0), v.max(0)
                centers = (hi + lo) * 0.5 @ transforms[:, :3] + transforms[:, 3]
                radii = (hi - lo) * 0.5 @ np.abs(transforms[:, :3]) + [0.42, 0.11, 0.42]
                for name, center, radius in zip(labels, centers, radii):
                    if radius.max() < 6 and abs(center[0]) < 195 and -260 < center[2] < 70:
                        props.append(name)
                        bounds.append([center - radius, center + radius])
            if sliding_seat(labels[0]):
                continue
            send(out, transforms)
            send(out, v)
            send(out, faces, np.uint32)
            send(out, uv[faces[:, 0], 0], np.uint16)
    send(out, [])
    send(out, bounds)
    return np.array(trees), props


def finish(directory, trees, props):
    with (directory / "rays.bin").open("rb") as f:
        probes = np.fromfile(f, np.uint8, 32 * 512 * 512 * 4).reshape(32, 512, 512, 4)
        survey(f, directory, trees, 4096, 0.09375, -80, "grounds", "surfaces")
        survey(f, directory, trees, 3072, 0.25, -110, "verges", "outer")
        sheltered = np.fromfile(f, np.uint8)
    hidden = [name for name, covered in zip(props, sheltered, strict=True) if covered]
    (directory / "sheltered.json").write_text(json.dumps(hidden, ensure_ascii=False))
    print(f"{len(hidden)} out of {len(props)} tested props completely in shade")
    # Keep vertical interpolation narrow to separate occupied floors.
    for channel in range(4):
        probes[..., channel] = ndimage.gaussian_filter(probes[..., channel], (0.32, 0.51, 0.51))
    probes.tofile(directory / "indirect.rgba")
    print("Daylight field", probes.shape)


def survey(source, directory, trees, side, pitch, center_z, layer, surface):
    ground = np.fromfile(source, np.uint8, side * side * 4).reshape(side, side, 4)
    surfaces = np.fromfile(source, np.int16, side * side * 2).reshape(side, side, 2)
    surfaces.tofile(directory / f"{surface}.bin")
    kinds = ground[..., 2].copy()
    for channel in [0, 1]:
        ground[..., channel] = ndimage.gaussian_filter(ground[..., channel], 0.72 if channel == 0 else 2.5)
    # Green-to-path transition, with narrow gaps closed for joints and blades.
    mask = ndimage.binary_closing(kinds == 1, iterations=max(1, round(0.19 / pitch)))
    mask = ndimage.binary_opening(mask, iterations=1)
    distance = ndimage.distance_transform_edt(~mask) - ndimage.distance_transform_edt(mask)
    # Match the channels in metres so the two samplings can blend.
    ground[..., 2] = np.clip(128 + 64 * pitch * distance, 0, 255)
    pixels = np.floor((trees - [0.0, center_z]) / pitch + side * 0.5).astype(int)
    pixels = pixels[((pixels >= 0) & (pixels < side)).all(axis=1)]
    empty = np.ones(kinds.shape, bool)
    empty[pixels[:, 1], pixels[:, 0]] = False
    ground[..., 3] = np.clip(128 * pitch * ndimage.distance_transform_edt(empty), 0, 255)
    ground.tofile(directory / f"{layer}.rgba")
    print(layer, ground.shape, "tree wells", len(pixels))


def furniture_contacts(campus, directory, program):
    """Project near-field occlusion per shared mesh. A sliding seat takes its shadow with it."""
    entries = {}
    stream = io.BytesIO()
    with campus.open("rb") as source:
        header(source)
        for labels, _, points, _, faces in opaque_surfaces(source):
            name = labels[0]
            if not (
                sliding_seat(name)
                or name.endswith(("Writing desk", "Teacher desk", "Pressed-steel supplies cupboard"))
                or name.startswith(
                    (
                        "Study table",
                        "Administration   /   writing desk",
                        "Folding chair",
                        "Vocal ensemble • folding chair",
                        "Ward stool",
                        "Table   /   round maple",
                        "Gallery bench",
                        "Waiting bench",
                        "Workbench",
                        "High stool",
                        "Oak slats   /   reading bench",
                    )
                )
            ):
                continue
            lo, hi = points.min(0), points.max(0)
            if abs(lo[1]) > 0.025:
                raise ValueError(f"Check the foot height of {name}")
            lo -= [0.64, 0.012, 0.64]
            hi += [0.64, 0.0, 0.64]
            send(stream, [[lo, hi]])
            send(stream, points)
            send(stream, faces, np.uint32)
            entries[name] = [*((lo + hi)[[0, 2]] * 0.5).tolist(), *(hi - lo)[[0, 2]].tolist()]
    send(stream, [])
    result = subprocess.run(
        [program, "--contacts"], input=stream.getvalue(), stdout=subprocess.PIPE, check=True
    )
    masks = np.frombuffer(result.stdout, np.uint8).reshape(len(entries), 192, 192)
    if not entries or np.any(masks.max(axis=(1, 2)) < 64):
        raise ValueError("Missing or empty furniture projections")
    # A few millimetres of reconstruction filtering avoid stipple around the feet.
    masks = ndimage.gaussian_filter(masks, (0, 0.81, 0.81))
    with (directory / "contacts.bin").open("wb") as output:
        output.write(struct.pack("<4sII", b"AO01", len(entries), masks.shape[1]))
        for (name, box), mask in zip(entries.items(), masks, strict=True):
            label = name.encode()
            output.write(struct.pack("<I", len(label)))
            output.write(label)
            output.write(struct.pack("<4f", *box))
            output.write(mask.tobytes())
    print(f"Traced contact shadows for {len(entries)} furniture meshes")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campus", type=Path)
    parser.add_argument("--rays", type=int, default=256)
    args = parser.parse_args()
    directory = args.campus.resolve().parent
    program = compile_baker(directory)
    furniture_contacts(args.campus, directory, program)
    with (
        (directory / "rays.bin").open("wb") as result,
        args.campus.open("rb") as source,
        subprocess.Popen([program, str(args.rays)], stdin=subprocess.PIPE, stdout=result) as process,
    ):
        with process.stdin as out:
            trees, props = upload(source, out)
        if process.wait() != 0:
            raise RuntimeError("Failed to trace campus lighting")
    finish(directory, trees, props)


if __name__ == "__main__":
    main()
