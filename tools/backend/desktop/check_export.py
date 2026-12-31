"""Run the shipped app with an isolated QA autoload and a fresh save. No build tools are needed."""

import argparse
import gzip
import os
import shutil
import sqlite3
import subprocess
import tempfile
from contextlib import closing
from pathlib import Path

HERE = Path(__file__).resolve().parent


def game_path(path, wine):
    # Wine maps its host's root to Z by default. Native Windows needs a forward-slash drive path.
    return ("Z:" if wine else "") + path.resolve().as_posix()


def verify(args, root):
    bundle = args.install / "Tracen.app"
    if bundle.is_dir():
        if args.wine:
            raise ValueError("Wine is only applicable to a Windows export")
        dest = root / bundle.name
        shutil.copytree(bundle, dest, symlinks=True)
        exe = next((dest / "Contents/MacOS").iterdir())
    else:
        exe = root / "Tracen.exe"
        shutil.copy2(args.install / exe.name, exe)
        shutil.copytree(args.install / "tracen", root / "tracen")
    for model in args.model:
        if model.suffix.lower() != ".glb":
            raise ValueError(f"Expected a local GLB, got {model}")
        sidecar = root / "characters"
        sidecar.mkdir(exist_ok=True)
        shutil.copyfile(model, sidecar / model.name)
    script = root / "career_check.gd"
    shutil.copyfile(HERE / "check_install.gd", script)
    driver = game_path(script, args.wine)
    if '"' in driver or "\n" in driver:
        raise ValueError("Unexpected test path")
    (exe.parent / "override.cfg").write_text(f'[autoload]\nDesktopCheck="*{driver}"\n', encoding="utf-8")
    fixture = HERE.parents[2] / "backend/src/test/resources/current/workouts.sqlite.gz"
    for target in ("converted", "incompatible"):
        (root / target).mkdir()
        (root / target / "careers.sqlite").write_bytes(gzip.decompress(fixture.read_bytes()))
    blocked = root / "incompatible/careers.sqlite"
    with closing(sqlite3.connect(blocked)) as db:
        db.execute("UPDATE race_attempts SET state_format=1")
        db.commit()
    before = blocked.read_bytes()
    log = root / "test.log"
    display = ["--resolution", "1280x720", "--max-fps", "60"] if args.render else ["--headless"]
    command = [exe, *display, "--log-file", game_path(log, args.wine), "--quit-after", "40000", "--",
               "--saves", game_path(root, args.wine)]
    if args.render:
        command += ["--capture", game_path(root / "race.png", args.wine)]
    if args.max_device_bytes is not None:
        command += ["--max-device-bytes", str(args.max_device_bytes)]
    if args.quick:
        command.append("--quick")
    if args.tier is not None:
        command += ["--tier", str(args.tier)]
    if args.wine:
        command.insert(0, args.wine)
    env = os.environ.copy()
    env.pop("JAVA_HOME", None)
    run = subprocess.run(command, check=False, cwd=root, env=env, timeout=265, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    report = run.stdout.decode("utf-8", errors="replace")
    if log.exists():
        report = log.read_text(encoding="utf-8", errors="replace") or report
    print(report.strip())
    if blocked.read_bytes() != before:
        raise RuntimeError("Incompatible save was changed")
    if args.render:
        for shot in ("race", "practice"):
            source = root / f"{shot}.png"
            if source.is_file():
                destination = HERE.parents[2] / "backend/target" / f"{args.install.name}-{shot}.png"
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, destination)
                print(destination)
    if run.returncode or "Desktop career passed" not in report or "ERROR:" in report:
        raise RuntimeError(f"Desktop check failed (exit {run.returncode})")
    # A failed game startup can leave the conversion fixture untouched.
    # Report that failure first and verify the upgrade on a completed run.
    with closing(sqlite3.connect(root / "converted/careers.sqlite")) as db:
        if db.execute("SELECT max(version) FROM schema_history").fetchone() != (7,):
            raise RuntimeError("Desktop check did not upgrade the test copy to schema 7")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("install", type=Path, help="Directory containing Tracen.app or Tracen.exe")
    parser.add_argument("--render", action="store_true", help="Open a graphics window and capture the race and campus sprint")
    parser.add_argument("--max-device-bytes", type=int, help="Fail if the rendered run reaches this device allocation")
    parser.add_argument("--quick", action="store_true", help="Skip finishing the race and replay, still run the campus sprint")
    parser.add_argument("--tier", type=int, choices=(0, 1, 2), help="Temporary graphics profile, High (0), 2 GB (1) or experimental (2)")
    parser.add_argument("--model", action="append", type=Path, default=[], help="Inject a local model for this test")
    parser.add_argument("--wine", type=Path, help="Absolute launcher for an isolated Wine prefix")
    args = parser.parse_args()
    if args.max_device_bytes is not None and (not args.render or args.max_device_bytes <= 0):
        parser.error("--max-device-bytes requires --render and a positive limit")
    with tempfile.TemporaryDirectory(prefix="tracen install ") as name:
        verify(args, Path(name).resolve())


if __name__ == "__main__":
    main()
