"""Exercise Apply-Defaults against disposable layouts; never touch a live layout."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent
BASE = {
    "Groups": [{"Name": "Synthetic", "Pixels": [0, 1, 2], "Reverse": True}],
    "Calibration": {"HueShift": 17, "WhitePoint": [1, 0.9, 0.8]},
    "Label": "2026-01-02T03:04:05Z",
    "Keys": "Unrelated future field",
    "Monitor": 2,
    "MonitorHardwareId": "synthetic",
    "WindowSource": {"name": "synthetic"},
    "UseCornerLampFeed": False,
    "StartLightsOnOpen": False,
}
EXPECTED = {
    "Monitor": None,
    "MonitorHardwareId": None,
    "WindowSource": None,
    "UseCornerLampFeed": True,
    "StartLightsOnOpen": True,
}


class ApplyDefaults(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.layout = self.root / "layout.json"
        self.backup = self.root / "backup"
        self.script = ROOT / "Apply-Defaults.ps1"
        shell = shutil.which("pwsh")
        if shell is None:
            raise RuntimeError("PowerShell 7.5+ (pwsh) is required")
        self.shell = shell

    def write(self, value):
        raw = (json.dumps(value, indent=2) + "\n").encode("utf-8-sig")
        self.layout.write_bytes(raw)
        return raw

    def apply(self):
        return subprocess.run(
            [self.shell, "-NoProfile", "-NonInteractive", "-File", str(self.script),
             "-LayoutPath", str(self.layout), "-BackupDirectory", str(self.backup)],
            text=True, capture_output=True, timeout=20,
        )

    def assert_clean(self):
        self.assertEqual(list(self.root.glob("layout.json.*.tmp")), [])

    def reject(self, raw, message):
        result = self.apply()
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn(message, result.stderr)
        self.assertEqual(self.layout.read_bytes(), raw)
        self.assert_clean()

    def test_source_switch_and_exact_backup(self):
        raw = self.write(BASE)
        result = self.apply()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "APPLIED_DEFAULTS")
        self.assertEqual((self.backup / "layout.json").read_bytes(), raw)
        self.assertEqual(json.loads(self.layout.read_bytes()), BASE | EXPECTED)
        self.assert_clean()

    def test_refuses_empty_groups_without_a_backup_or_write(self):
        raw = self.write(BASE | {"Groups": []})
        self.reject(raw, "at least one LED group")
        self.assertFalse(self.backup.exists())

    def test_refuses_a_top_level_array_without_a_backup_or_write(self):
        raw = self.write([BASE])
        self.reject(raw, "at least one LED group")
        self.assertFalse(self.backup.exists())

    def test_refuses_case_collision_without_a_backup_or_write(self):
        raw = self.write(BASE | {"monitor": 3})
        self.reject(raw, "unexpected casing")
        self.assertFalse(self.backup.exists())

    def test_refuses_existing_backup_without_a_write(self):
        raw = self.write(BASE)
        self.backup.mkdir()
        protected = self.backup / "layout.json"
        protected.write_bytes(b"previous backup")
        self.reject(raw, "fresh backup directory")
        self.assertEqual(protected.read_bytes(), b"previous backup")

    def test_refuses_truncating_deep_unrelated_data(self):
        nested = None
        for _ in range(105):
            nested = {"child": nested}
        raw = self.write(BASE | {"Nested": nested})
        self.reject(raw, "serialization has exceeded the set depth")
        self.assertFalse(self.backup.exists())

    def test_refuses_invalid_defaults_without_a_backup_or_write(self):
        raw = self.write(BASE)
        isolated = self.root / "setup"
        isolated.mkdir()
        self.script = isolated / self.script.name
        shutil.copyfile(ROOT / self.script.name, self.script)
        defaults = EXPECTED | {"UseCornerLampFeed": "true"}
        (isolated / "desktop-ambient-source.json").write_text(json.dumps(defaults), encoding="utf-8")
        self.reject(raw, "Unexpected source defaults")
        self.assertFalse(self.backup.exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
