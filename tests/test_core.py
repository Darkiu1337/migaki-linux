"""Unit tests for Migaki core engine detection, command building, and upscale logic."""
from __future__ import annotations

import json
import os
import struct
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from core import commands, detect, library, upscale


def _write_fake_pe(path: Path, machine: int) -> None:
    """Create a minimal valid PE header with the requested COFF Machine word."""
    buf = bytearray(0x100)
    buf[0:2] = b"MZ"
    struct.pack_into("<I", buf, 0x3C, 0x80)
    buf[0x80:0x84] = b"PE\0\0"
    struct.pack_into("<H", buf, 0x84, machine)
    path.write_bytes(bytes(buf))


class DetectTests(unittest.TestCase):
    def test_detects_rpgmaker_mv_and_mz(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "MyRPG"
            (root / "www" / "js").mkdir(parents=True)
            (root / "www" / "index.html").write_text("<html></html>")
            (root / "www" / "js" / "rpg_core.js").write_text("// mv")

            eng, runner, conf, det_root, detail = detect.detect_engine(root)
            self.assertEqual(eng, "rpgmaker-mv")
            self.assertEqual(runner, "rpgmaker")
            self.assertEqual(conf, "high")
            self.assertEqual(det_root, str(root))
            self.assertIn("MV", detail)

            # Selecting www/ subfolder normalizes back to parent root.
            eng2, _, _, det_root2, _ = detect.detect_engine(root / "www")
            self.assertEqual(eng2, "rpgmaker-mv")
            self.assertEqual(det_root2, str(root))

    def test_detects_renpy_native_vs_windows(self):
        with tempfile.TemporaryDirectory() as tmp:
            nat = Path(tmp) / "RenNative"
            (nat / "renpy").mkdir(parents=True)
            (nat / "game").mkdir(parents=True)
            (nat / "lib" / "py3-linux-x86_64").mkdir(parents=True)
            sh = nat / "RenNative.sh"
            sh.write_text("#!/bin/sh\n")
            sh.chmod(0o755)
            bin_eng = nat / "lib" / "py3-linux-x86_64" / "RenNative"
            bin_eng.write_bytes(b"\x7fELF")
            bin_eng.chmod(0o755)
            exe = nat / "RenNative.exe"
            _write_fake_pe(exe, 0x8664)

            summary = detect.detect_summary(exe)
            self.assertEqual(summary["engine"], "renpy-native")
            self.assertEqual(summary["runner"], "native")
            self.assertEqual(summary["target"], str(sh))
            self.assertTrue(summary["supports_renpy_tools"])

            # Windows-only Ren'Py routes native pick to proton automatically.
            win = Path(tmp) / "RenWin"
            (win / "renpy").mkdir(parents=True)
            (win / "game").mkdir(parents=True)
            wexe = win / "RenWin.exe"
            _write_fake_pe(wexe, 0x014C)
            rec = detect.reconcile(wexe, "native")
            self.assertEqual(rec["runner"], "proton")
            self.assertEqual(rec["target"], str(wexe))
            self.assertEqual(detect.pe_arch(wexe), "x86")

    def test_validate_rejects_windows_pe_on_native_runner(self):
        with tempfile.TemporaryDirectory() as tmp:
            exe = Path(tmp) / "Game.exe"
            _write_fake_pe(exe, 0x8664)
            err = library.validate_entry({"runner": "native", "path": str(exe)})
            self.assertIsNotNone(err)
            self.assertIn("Windows .exe", err)


class CommandAndUpscaleTests(unittest.TestCase):
    def test_proton_command_includes_renpy_renderer_and_wow64(self):
        game = {
            "runner": "proton",
            "path": "/games/VN/Game.exe",
            "variant": "Soft_L",
            "fps": "60",
            "hud": "1",
            "gpu": "auto (discrete GPU preferred)",
            "prefix_mode": "game",
            "lang": "ja_JP.UTF-8",
            "wow64": "0",
            "renpy_renderer": "gl2",
        }
        argv = commands.build_command(game, "vn")
        self.assertIn("--no-wow64", argv)
        self.assertIn("--hud", argv)
        self.assertIn("--renpy-renderer", argv)
        self.assertIn("gl2", argv)
        self.assertIn("--prefix-mode", argv)
        self.assertIn("game", argv)

    def test_run_mode_is_truthful_when_upscale_enabled(self):
        game = {"upscale": "1", "shaders": "1", "variant": "L", "hud": "0"}
        with mock.patch("core.upscale.filter_for", return_value="cunny-4x24"):
            mode = commands.run_mode(game, "g1")
        self.assertIn("2x upscale", mode)
        self.assertIn("4x24", mode)
        self.assertNotIn("shaders L", mode)

    def test_upscale_verdict_math(self):
        rec_exact = upscale.recommend(
            {"observed_input": "960x540", "observed_cnn": "1920x1080", "render": "960x540"},
            mon=(1920, 1080),
        )
        self.assertEqual(rec_exact["verdict"], "exact")
        self.assertEqual(rec_exact["scale"], 1.0)

        rec_down = upscale.recommend(
            {"observed_input": "1280x720", "observed_cnn": "2560x1440", "render": "1280x720"},
            mon=(1920, 1080),
        )
        self.assertEqual(rec_down["verdict"], "downscale")
        self.assertGreater(rec_down["scale"], 1.0)


if __name__ == "__main__":
    unittest.main()
