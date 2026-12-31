"""Desktop packaging checks using temporary files only."""

import json
import re
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

if __package__:
    from . import check_export, package
else:
    import check_export
    import package


ROOT = Path(__file__).resolve().parents[3]


class ReleaseVersion(unittest.TestCase):
    def test_desktop_and_server_versions_agree(self):
        project = (ROOT / "project.godot").read_text(encoding="utf-8")
        build = (ROOT / "backend/build.sbt").read_text(encoding="utf-8")
        versions = re.findall(r'^config/version="([^"]+)"$', project, re.MULTILINE)
        self.assertEqual(len(versions), 1, "Set config/version in project.godot")
        self.assertEqual(re.findall(r'^ThisBuild / version := "([^"]+)"$', build, re.MULTILINE), versions)


class DesktopCheck(unittest.TestCase):
    def test_startup_error_precedes_unfinished_save_conversion(self):
        with tempfile.TemporaryDirectory() as temp:
            install = Path(temp) / "install"
            (install / "tracen").mkdir(parents=True)
            (install / "Tracen.exe").touch()
            work = Path(temp) / "work"
            work.mkdir()
            args = SimpleNamespace(install=install, model=[], render=False, max_device_bytes=None,
                                   quick=False, tier=None, wine=None)
            result = SimpleNamespace(stdout=b"ERROR: Local startup failed", returncode=1)
            with patch.object(check_export.subprocess, "run", return_value=result), patch("builtins.print"):
                with self.assertRaisesRegex(RuntimeError, "Desktop check failed"):
                    check_export.verify(args, work)
                result.stdout, result.returncode = b"Desktop career passed", 0
                other = Path(temp) / "incomplete"
                other.mkdir()
                with self.assertRaisesRegex(RuntimeError, "schema 7"):
                    check_export.verify(args, other)


class RegionPackaging(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.project = Path(scratch.name).resolve() / "project"
        self.stage = self.project / "backend/target/stage"
        paths = patch.multiple(package, ROOT=self.project, STAGE=self.stage)
        paths.start()
        self.addCleanup(paths.stop)
        for name in package.BUILD:
            path = self.project / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"GDPC fixture")
        self.pack = self.project / package.REGION_PACK
        self.tmp = self.project / "installation"
        self.tmp.mkdir()

    def test_presets_exclude_the_full_bake_and_any_second_copy_of_the_regions(self):
        presets = ROOT / "export_presets.cfg"
        filters = [row.split('"')[1].split(",") for row in presets.read_text(encoding="utf-8").splitlines()
                   if row.startswith("exclude_filter=")]
        self.assertEqual(len(filters), 2)
        for excluded in filters:
            for name in ["art/academy.scn", package.REGION_PACK, "art/regions/*"]:
                self.assertIn(name, excluded)

    def test_unresolved_pack_never_starts_export(self):
        self.pack.write_bytes(b"version https://git-lfs.github.com/spec/v1\n")
        with patch.object(package, "run") as run, self.assertRaisesRegex(ValueError, "region pack"):
            package.package(SimpleNamespace(), self.tmp)
        run.assert_not_called()

    def test_both_installation_layouts_copy_once_before_signing(self):
        (self.stage / "lib").mkdir(parents=True)
        courses = self.stage / "courses"
        courses.mkdir()
        index = {"catalog": "sample", "paths": {str(i): "v1" for i in range(138)}}
        (courses / "index.json").write_text(json.dumps(index))
        for key, version in index["paths"].items():
            (courses / f"{key}.json").write_text(json.dumps({"courseId": int(key), "version": version}))

        def export(*command):
            if "--script" in command:
                self.assertEqual(command[-1], "res://tools/backend/desktop/check_region_pack.gd")
            elif command[0] == "codesign":
                self.assertTrue((command[-1] / "Contents/Resources/tracen" / self.pack.name).is_file())
            elif command[-1].suffix == ".app":
                (command[-1] / "Contents/Resources").mkdir(parents=True)
            else:
                command[-1].touch()

        with patch.object(package, "run", side_effect=export), patch.object(package, "java_runtime"):
            for target, root in [("macos", "Tracen.app/Contents/Resources"), ("windows", ".")]:
                output = self.tmp / target
                output.mkdir()
                args = SimpleNamespace(target=target, godot="godot", runtime=None, debug=False)
                package.package(args, output)
                expected = output / root / "tracen" / self.pack.name
                self.assertEqual(list(output.rglob(self.pack.name)), [expected])
                self.assertEqual(expected.read_bytes(), self.pack.read_bytes())


if __name__ == "__main__":
    unittest.main()
