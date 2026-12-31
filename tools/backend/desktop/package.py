"""Build a desktop installation from a staged Java 21 server and the campus.

The public build uses practice runners.
Build in a fresh directory so a failed check leaves existing installs intact.
"""

import argparse
import hashlib
import json
import os
import platform
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
REGION_PACK = "art/academy-regions.pck"
BUILD = {
    REGION_PACK,
    "art/academy-summer/daylight.hdr",
    "art/academy-summer/albedo.res",
    "art/academy-summer/grounds.res",
    "art/academy-summer/indirect.res",
    "art/academy-summer/relief.res",
}
STAGE = ROOT / "backend/target/stage"
MODULES = (
    "java.base,java.desktop,java.management,java.naming,java.net.http,java.security.jgss,"
    "java.sql,jdk.charsets,jdk.crypto.ec,jdk.management,jdk.unsupported,jdk.zipfs"
)


def run(*command, cwd=ROOT):
    subprocess.run(list(map(str, command)), cwd=cwd, check=True)


def digest(path):
    checksum = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            checksum.update(chunk)
    return checksum.digest()


def copy_asset(source, destination):
    original = digest(source)
    shutil.copyfile(source, destination)
    if digest(destination) != original:
        raise ValueError(f"Copy verification failed: {destination}")


def java_runtime(folder, target, external):
    if external:
        release = (external / "release").read_text(encoding="utf-8")
        if 'JAVA_VERSION="21.' not in release:
            raise ValueError("Supply an unpacked Java 21 runtime for the target architecture")
        if target == "windows" and ('OS_ARCH="x86_64"' not in release or 'OS_NAME="Windows"' not in release):
            raise ValueError("The Windows template needs a Windows x86_64 runtime")
        modules = re.search(r'^MODULES="([^"]+)"', release, re.MULTILINE)
        if not modules or not set(MODULES.split(",")).issubset(modules[1].split()):
            raise ValueError(f"Required Java modules: {MODULES}")
        shutil.copytree(external, folder, symlinks=True)
    else:
        home = os.getenv("JAVA_HOME")
        jlink = Path(home) / "bin/jlink" if home else "jlink"
        run(jlink, "--add-modules", MODULES, "--strip-debug", "--no-header-files",
            "--no-man-pages", "--output", folder)
    program = "java.exe" if target == "windows" else "java"
    if not (folder / "bin" / program).is_file():
        raise ValueError("No matching Java launcher in this runtime")


def package(args, tmp):
    for name in sorted(BUILD):
        path = ROOT / name
        if not path.is_file() or path.resolve() != path:
            raise ValueError(f"Missing or indirect campus asset {name}.")
    pack = ROOT / REGION_PACK
    with pack.open("rb") as stream:
        if stream.read(4) != b"GDPC":
            raise ValueError(f"Invalid Godot region pack or unresolved LFS pointer: {pack}")
    run(args.godot, "--headless", "--path", ROOT, "--script", "res://tools/backend/desktop/check_region_pack.gd")
    mac = args.target == "macos"
    preset = "macOS" if mac else "Windows Desktop"
    # This directory can later hold optional character files. Keep the editor from
    # importing a local installation back into the project, including linked assets.
    (tmp / ".gdignore").touch()
    game = tmp / ("Tracen.app" if mac else "Tracen.exe")
    run(args.godot, "--headless", "--path", ROOT, "--export-debug" if args.debug else "--export-release",
        preset, game)
    if not game.exists():
        raise RuntimeError("The Godot export is missing")
    service = (game / "Contents/Resources" if mac else tmp) / "tracen"
    service.mkdir()
    # load_resource_pack() mounts a real file. Keep it out of the main game
    # PCK and include it in the final macOS signature.
    copy_asset(pack, service / pack.name)
    for part in ("lib", "courses"):
        shutil.copytree(STAGE / part, service / part)
    index = json.loads((service / "courses/index.json").read_bytes())
    if len(index["paths"]) != 138:
        raise ValueError("Invalid course count")
    for key, version in index["paths"].items():
        course = json.loads((service / "courses" / f"{key}.json").read_bytes())
        if int(key) != course["courseId"] or course["version"] != version:
            raise ValueError(f"Invalid course {key}")
    java_runtime(service / "runtime", args.target, args.runtime)
    if mac:
        run("codesign", "--force", "--deep", "--timestamp=none", "--sign", "-", game)
        run("codesign", "--verify", "--deep", "--strict", game)
    print(f"Staged {preset}  ·  catalog {index['catalog']}  ·  {len(index['paths'])} paths")


def main():
    host = {"Darwin": "macos", "Windows": "windows"}.get(platform.system())
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=["macos", "windows"])
    parser.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    parser.add_argument("--runtime", type=Path, help="Unpacked, verified Java 21 runtime for target OS")
    parser.add_argument("--output", type=Path, help="New installation directory")
    parser.add_argument("--skip-build", action="store_true", help="Reuse a verified sbt stage")
    parser.add_argument("--debug", action="store_true")
    args = parser.parse_args()
    if args.target == "macos" and host != "macos":
        parser.error("macOS packages require local codesign")
    if host != args.target and not args.runtime:
        parser.error("Cross-exporting to Windows requires --runtime")
    out = (args.output or ROOT / "exports" / f"career-{args.target}").resolve()
    if out.exists():
        parser.error(f"Keep existing installation {out}. Supply a new directory with --output.")
    if not (ROOT / REGION_PACK).is_file():
        parser.error(f"Install or bake {REGION_PACK} before exporting.")
    out.parent.mkdir(parents=True, exist_ok=True)
    if not args.skip_build:
        run(shutil.which("sbt") or "sbt", "-batch", "test", "checkApi", "checkArchitecture", "stage", cwd=ROOT / "backend")
    with tempfile.TemporaryDirectory(dir=out.parent, prefix=".tracen-") as scratch:
        tmp = Path(scratch) / "install"
        tmp.mkdir()
        package(args, tmp)
        tmp.rename(out)
    print(out)


if __name__ == "__main__":
    main()
