"""Download the CC0 sources and pack linear, co-registered texture channels for Godot."""

import argparse
import json
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path

import numpy as np
from PIL import Image

SOURCES = json.loads(Path(__file__).with_name("polyhaven.json").read_text())
ART = Path(__file__).resolve().parents[3] / "art/academy-summer"
CDN = "https://dl.polyhaven.org/file/ph-assets"
SKY = "kloofendal_48d_partly_cloudy_puresky"


def obtain(job):
    directory, asset, filename, digest = job
    target = directory / filename
    if not target.is_file():
        source = "HDRIs/hdr/4k" if asset == SKY else f"Textures/jpg/1k/{asset}"
        partial = target.with_suffix(".part")
        subprocess.run(
            [
                "curl",
                "--fail",
                "--silent",
                "--show-error",
                "--location",
                "--retry",
                "3",
                "--connect-timeout",
                "12",
                "--max-time",
                "150",
                "-A",
                "UmamuSimulator/1.0",
                f"{CDN}/{source}/{filename}",
                "-o",
                partial,
            ],
            check=True,
        )
        if sha256(partial.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Unexpected download for {filename}")
        partial.replace(target)
    if sha256(target.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Damaged scan {target}")


def channel(directory, name, key, mode="L"):
    with Image.open(directory / SOURCES[name]["files"][key][0]) as image:
        if image.size != (1024, 1024):
            raise ValueError(f"Wrong scan size for {name}")
        return np.array(image.convert(mode))


def pack(directory):
    directory.mkdir(parents=True, exist_ok=True)
    jobs = [(directory, k, *entry) for k, v in SOURCES.items() for entry in v["files"].values()]
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(obtain, jobs))
    ART.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(directory / SOURCES[SKY]["files"]["hdri"][0], ART / "daylight.hdr")
    with (directory.parent / "scans.bin").open("wb") as output:
        for name in SOURCES:
            if name == SKY:
                continue

            # Store linear reflectance relative to its measured mean. This
            # preserves Tracen's brick/roof/wood hues through mip filtering.
            srgb = channel(directory, name, "Diffuse", "RGB").astype(np.float32) / 255
            light = np.where(srgb < 0.04045, srgb / 12.92, ((srgb + 0.055) / 1.055) ** 2.4)
            gain = light / np.maximum(0.01, light.mean(axis=(0, 1), dtype=np.float64))
            albedo = np.clip(64 * gain + 0.5, 0, 255).astype(np.uint8)
            np.dstack((albedo, channel(directory, name, "Displacement"))).tofile(output)
            np.dstack(
                (channel(directory, name, "nor_gl", "RGB")[:, :, :2], channel(directory, name, "Rough"))
            ).tofile(output)
    print(f"Prepared {len(SOURCES) - 1} scans and the summer HDR sky from Poly Haven")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build_directory", type=Path)
    pack(parser.parse_args().build_directory / "raw")
