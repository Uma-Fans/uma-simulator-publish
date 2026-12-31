"""Mutation tests for the Scala to Godot contract. All edits are made on disposable copies."""

import os
import re
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
JAR = os.getenv("SBT_LAUNCH_JAR")
SBT = ["java", "-Dsbt.supershell=false", "-jar", JAR] if JAR else ["sbt", "-batch"]


def build(root, *tasks, reject=None):
    process = subprocess.run([*SBT, *tasks], cwd=root / "backend", check=False, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, text=True)
    if (process.returncode == 0) != (reject is None) or (reject and reject not in process.stdout):
        raise AssertionError(process.stdout[-4000:])
    return process.stdout


def files(root):
    return {p.relative_to(root): p.read_bytes() for p in root.rglob("*.gd*")}


def check(root):
    for source in ("backend/src/main", "backend/src/tooling", "backend/build.sbt",
                   "backend/project/build.properties", "tools/backend/build_catalog.py",
                   "design/mechanism", "game/main/apis", "game/main/career/workouts"):
        dest = root / source
        dest.parent.mkdir(parents=True, exist_ok=True)
        if (ROOT / source).is_dir():
            shutil.copytree(ROOT / source, dest)
        else:
            shutil.copy2(ROOT / source, dest)

    scala = root / "backend/src/main/scala/services"
    api = root / "game/main/apis"
    build(root, "generateApi", "checkApi", "stage")
    # Shared results and nested records follow the defining service across API calls.
    accept_loss = (api / "race/AcceptLossMessage.gd").read_text()
    assert 'preload("res://game/main/apis/career/types/TurnResult.gd")' in accept_loss
    turn = (api / "career/models/TurnResult.gd").read_text()
    assert 'preload("res://game/main/apis/race/models/RaceResult.gd")' in turn
    assert 'preload("res://game/main/apis/training/models/TrainingReport.gd")' in turn
    venue = root / "game/main/career/workouts/venue_data.gd"
    generated = venue.read_bytes()
    expected = files(api)
    build(root, "generateApi", "checkApi")
    assert expected == files(api) and generated == venue.read_bytes()
    venue.write_bytes(generated + b"\n# drift\n")
    build(root, "checkApi", reject="Stale venue data")
    build(root, "generateApi", "checkApi")
    assert generated == venue.read_bytes()
    venue_uid = venue.with_suffix(".gd.uid")
    uid_bytes = venue_uid.read_bytes()
    venue_uid.unlink()
    build(root, "checkApi", reject="missing Godot UID")
    venue_uid.write_bytes(uid_bytes)
    print("Repeatable API and venue generation, stale venue and absent UID rejected", flush=True)
    jar = next((root / "backend/target/stage/lib").glob("tracen_*.jar"))
    with zipfile.ZipFile(jar) as packaged:
        assert not any(name in path for name in ("GenerateGodot", "PackCourses", "ValidateSkills", "ExportVenues", "VerifyDatabase")
                       for path in packaged.namelist())
    with (scala / "training/utils/Drills.scala").open("a") as out:
        out.write("\n// Local rule comment\n")
    report = build(root, "compile")
    count = sum(map(int, re.findall(r"compiling (\d+) Scala source", report)))
    assert 0 < count < 10, report
    print("Comment-only change rebuilt", count, "source(s)", flush=True)
    changes = [
        ("training/objects/FieldPoint.scala", "z: Double\n", "z: Double, nestedProbe: Double = 0\n", "nestedProbe"),
        ("training/objects/TrainingMode.scala", "case Manual, Automatic", "case Manual, Automatic, AuditMode", "AuditMode"),
        ("training/objects/DrillSample.scala", "objectId: String\n",
         "objectId: String, optionalProbe: Option[Int] = None\n", "optionalProbe"),
        ("race/objects/RaceSnapshot.scala", "finished: Boolean\n", "finished: Boolean, streamProbe: Int = 0\n",
         "streamProbe"),
    ]
    for filename, before, after, key in changes:
        path = scala / filename
        original = path.read_text()
        assert original.count(before) == 1, filename
        path.write_text(original.replace(before, after))
        build(root, "generateApi")
        incremental = files(api)
        build(root, "clean", "generateApi", "checkApi")
        owner = filename.split("/", 1)[0]
        assert key in (api / owner / "contracts.gd").read_text() and incremental == files(api), filename
        print("Clean and incremental output agree for", key, flush=True)
    schema = api / "training/contracts.gd"
    saved = schema.read_bytes()
    schema.write_bytes(saved + b"\n# drift\n")
    build(root, "checkApi", reject="Missing or stale API: training/contracts.gd")
    schema.write_bytes(saved)
    caller = api / "career/RestMessage.gd"
    renamed = caller.with_name("UnexpectedMessage.gd")
    caller.rename(renamed)
    build(root, "checkApi", reject="obsolete callers")
    renamed.rename(caller)
    uid = caller.with_suffix(".gd.uid")
    old = uid.read_bytes()
    uid.unlink()
    build(root, "checkApi", reject="Missing UID")
    uid.write_bytes(old)
    orphan = api / "career/Orphan.gd.uid"
    orphan.write_bytes(old)
    build(root, "checkApi", reject="Orphan API UID")
    orphan.unlink()
    registry = root / "backend/src/tooling/scala/services/system/routes/GenerateGodot.scala"
    registry.write_text(registry.read_text().replace("val types = (PublicApi.error ::",
                        'val types = (Wire.Record("RaceSnapshot",Nil) :: PublicApi.error ::'))
    build(root, "checkApi", reject="Conflicting public types")
    print("Rejected renamed caller, missing UID, orphaned UID and conflicting declaration")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="tracen-incremental-") as work:
        check(Path(work))
