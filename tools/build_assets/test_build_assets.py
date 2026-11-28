"""Регрессии безопасной сборки на небольших настоящих PNG."""
from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import build_assets
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "_vendor"))
from PIL import Image

SCRIPT = Path(__file__).with_name("build_assets.py")


class BuildAssetsTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.textures = self.root / "source" / "texturepacks"
        self.overlays = self.root / "source" / "overlaypacks"
        self.output = self.root / "assets"
        item = self.textures / "base" / "red" / "items" / "medicine"
        item.mkdir(parents=True)
        Image.new("RGBA", (64, 64), (255, 0, 0, 255)).save(item / "icon.png")
        Image.new("RGBA", (3, 2), (0, 255, 0, 255)).save(item / "sprite.png")
        pack = self.overlays / "status"
        (pack / "overlays").mkdir(parents=True)
        Image.new("RGBA", (2, 3), (0, 0, 255, 128)).save(pack / "overlays" / "mark.png")
        (pack / "item_overlays").mkdir()
        self.mapping = pack / "item_overlays" / "base.json"
        self.mapping.write_text('[{"overlay":"mark","item":"medicine"}]', encoding="utf-8")
        (self.output / "texturepacks").mkdir(parents=True)
        (self.output / "texturepacks" / "previous.txt").write_text("old", encoding="utf-8")
        (self.output / "texts").mkdir()
        (self.output / "texts" / "keep.txt").write_text("keep", encoding="utf-8")

    def run_builder(self, *extra):
        return subprocess.run([sys.executable, "-B", str(SCRIPT),
            "--texturepacks-dir", str(self.textures), "--overlaypacks-dir", str(self.overlays),
            "--assets-dir", str(self.output), *extra], capture_output=True, text=True, encoding="utf-8")

    def snapshot(self):
        return {str(p.relative_to(self.root)): (p.read_bytes() if p.is_file() else None)
                for p in self.root.rglob("*")}

    def test_invalid_mapping_keeps_existing_output_even_with_clean(self):
        self.mapping.write_text('[{"overlay":"missing","item":"medicine"}]', encoding="utf-8")
        before = self.snapshot()
        result = self.run_builder("--clean")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.snapshot(), before)

    def test_whitespace_ids_are_rejected_before_io_and_keep_output(self):
        for field, padded in (("overlay", " mark "), ("item", " medicine ")):
            with self.subTest(field=field):
                row = {"overlay": "mark", "item": "medicine"}
                row[field] = padded
                self.mapping.write_text(json.dumps([row]), encoding="utf-8")
                before = self.snapshot()
                with patch.object(build_assets.tempfile, "mkdtemp", side_effect=AssertionError("Слишком ранний I/O")):
                    with self.assertRaises(build_assets.BuildError):
                        build_assets.run(build_assets.parse_args([
                            "--texturepacks-dir", str(self.textures), "--overlaypacks-dir", str(self.overlays),
                            "--assets-dir", str(self.output), "--clean"]))
                self.assertEqual(self.snapshot(), before)

    def test_duplicate_item_binding_is_rejected(self):
        self.mapping.write_text('[{"overlay":"mark","item":"medicine"},{"overlay":"mark","item":"medicine"}]', encoding="utf-8")
        before = self.snapshot()
        result = self.run_builder("--clean")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.snapshot(), before)

    def test_invalid_atlas_width_keeps_existing_output(self):
        before = self.snapshot()
        result = self.run_builder("--sprite-atlas-width", "0")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.snapshot(), before)

    def test_dry_run_does_not_change_files_or_directories(self):
        before = self.snapshot()
        result = self.run_builder("--clean", "--dry-run")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.snapshot(), before)

    def test_help_and_import_work_without_project_inputs_or_pillow(self):
        isolated = self.root / "isolated.py"
        isolated.write_bytes(SCRIPT.read_bytes())
        before = sorted(self.root.rglob("*"))
        help_result = subprocess.run([sys.executable, "-B", "-S", str(isolated), "--help"],
                                     capture_output=True, text=True, encoding="utf-8")
        self.assertEqual(help_result.returncode, 0, help_result.stderr)
        self.assertIn("Параметры:", help_result.stdout)
        self.assertNotIn("usage:", help_result.stdout)
        import_result = subprocess.run([sys.executable, "-B", "-S", "-c",
            "import runpy; runpy.run_path(__import__('sys').argv[1])", str(isolated)],
            capture_output=True, text=True, encoding="utf-8")
        self.assertEqual(import_result.returncode, 0, import_result.stderr)
        self.assertEqual(import_result.stdout, "")
        self.assertEqual(sorted(self.root.rglob("*")), before)

    def test_failure_installing_second_tree_restores_both_originals(self):
        (self.output / "overlaypacks").mkdir()
        (self.output / "overlaypacks" / "old.txt").write_text("old-overlay")
        before = {str(p.relative_to(self.output)): p.read_bytes()
                  for p in self.output.rglob("*") if p.is_file()}
        staged = self.root / "staged"
        backup = self.root / "backup"
        backup.mkdir()
        for name in ("texturepacks", "overlaypacks"):
            (staged / name).mkdir(parents=True)
            (staged / name / "new.txt").write_text("new")
        original_replace = Path.replace

        def fail_second(source, destination):
            if source == staged / "overlaypacks":
                raise OSError("Проверочный отказ второй замены")
            return original_replace(source, destination)

        with patch.object(Path, "replace", fail_second):
            with self.assertRaises(OSError):
                build_assets.publish(staged, self.output, backup)
        after = {str(p.relative_to(self.output)): p.read_bytes()
                 for p in self.output.rglob("*") if p.is_file()}
        self.assertEqual(after, before)

    def test_plain_build_preserves_additional_files(self):
        result = self.run_builder()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.output / "texturepacks" / "previous.txt").read_text(), "old")

    def test_output_cannot_replace_source_tree(self):
        source_before = self.mapping.read_bytes()
        result = self.run_builder("--assets-dir", str(self.root / "source"), "--clean")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("пересекается с исходниками", result.stderr)
        self.assertEqual(self.mapping.read_bytes(), source_before)

    def test_success_writes_pixels_and_matching_metadata(self):
        result = self.run_builder("--clean")
        self.assertEqual(result.returncode, 0, result.stderr)
        base = self.output / "texturepacks" / "base"
        rows = json.loads((base / "item_atlas.json").read_text(encoding="utf-8"))
        self.assertEqual(rows, [{"item": "medicine", "texture": "red", "icon_x": 0, "icon_y": 0,
            "icon_width": 64, "icon_height": 64, "sprite_x": 0, "sprite_y": 0,
            "sprite_width": 3, "sprite_height": 2}])
        with Image.open(base / "icons.png") as image:
            self.assertEqual(image.getpixel((0, 0)), (255, 0, 0, 255))
        with Image.open(base / "sprites.png") as image:
            self.assertEqual(image.size, (512, 4))
            self.assertEqual(image.getpixel((2, 1)), (0, 255, 0, 255))
        overlay = self.output / "overlaypacks" / "status"
        with Image.open(overlay / "atlas.png") as image:
            self.assertEqual(image.getpixel((0, 0)), (0, 0, 255, 128))
        self.assertEqual(json.loads((overlay / "overlay_atlas.json").read_text()),
            [{"overlay": "mark", "x": 0, "y": 0, "width": 2, "height": 3}])
        self.assertFalse((self.output / "texturepacks" / "previous.txt").exists())
        self.assertEqual((self.output / "texts" / "keep.txt").read_text(), "keep")


if __name__ == "__main__":
    unittest.main()

