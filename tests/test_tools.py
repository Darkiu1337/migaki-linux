"""Unit tests for Migaki's RPG Maker and Ren'Py tool modules.

The suite is intentionally self-contained: every game tree, state file,
backup directory and cache lives under a temporary directory, and no test
performs a network request.
"""
from __future__ import annotations

import json
import pickle
import shutil
import sys
import tempfile
import unittest
import zipfile
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from core import tools_renpy as renpy_tools
from core import tools_rpgmaker as rpg_tools


class TempDirTestCase(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="migaki-tools-test-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.state_path = self.tmp / "state" / "tools_state.json"
        self.backup_dir = self.tmp / "backups"
        self.cache_dir = self.tmp / "cache" / "urm"

    # -- filesystem helpers -------------------------------------------------

    def write(self, path: Path, text: str, encoding: str = "utf-8") -> Path:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding=encoding)
        return path

    def write_bytes(self, path: Path, data: bytes) -> Path:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        return path

    def make_mv_game(self, name: str = "mv-game") -> tuple[Path, Path]:
        root = self.tmp / name
        js = root / "www" / "js"
        (js / "plugins").mkdir(parents=True)
        self.write(root / "www" / "index.html", "<html></html>")
        self.write(js / "plugins.js", "var $plugins =\n[\n];\n")
        return root, js

    def make_mz_game(self, name: str = "mz-game") -> tuple[Path, Path]:
        root = self.tmp / name
        js = root / "js"
        (js / "plugins").mkdir(parents=True)
        self.write(root / "index.html", "<html></html>")
        self.write(js / "rmmz_core.js", "// RPG Maker MZ core")
        self.write(js / "plugins.js", "var $plugins =\n[\n];\n")
        return root, js

    def make_renpy_game(self, name: str = "renpy-game") -> tuple[Path, Path]:
        root = self.tmp / name
        game = root / "game"
        (root / "renpy").mkdir(parents=True, exist_ok=True)
        game.mkdir(parents=True, exist_ok=True)
        return root, game


# ---------------------------------------------------------------------------
# RPG Maker
# ---------------------------------------------------------------------------

class RpgMakerTests(TempDirTestCase):
    def test_find_js_dir_mv_mz_and_direct_js(self) -> None:
        mv_root, mv_js = self.make_mv_game("mv")
        self.assertEqual(rpg_tools.find_js_dir(mv_root), mv_js)
        self.assertEqual(rpg_tools.engine_variant(mv_js), "MV")

        mz_root, mz_js = self.make_mz_game("mz")
        self.assertEqual(rpg_tools.find_js_dir(mz_root), mz_js)
        self.assertEqual(rpg_tools.engine_variant(mz_js), "MZ")

        # A path pointing straight at js/ must also resolve.
        self.assertEqual(rpg_tools.find_js_dir(mz_js), mz_js)
        self.assertIsNone(rpg_tools.find_js_dir(self.tmp / "not-a-game"))

    def test_install_and_uninstall_every_plugin(self) -> None:
        root, js = self.make_mv_game()
        original = (js / "plugins.js").read_bytes()

        for key, spec in rpg_tools.PLUGINS.items():
            result = rpg_tools.toggle_plugin(
                root, key, True, state_path=self.state_path, backup_dir=self.backup_dir
            )
            self.assertTrue(result["ok"], result)
            self.assertTrue(result["active"])
            self.assertTrue((js / "plugins" / spec.filename).is_file())
            self.assertEqual(
                (js / "plugins" / spec.filename).read_text(encoding="utf-8"),
                spec.source,
            )

        text = (js / "plugins.js").read_text(encoding="utf-8")
        for spec in rpg_tools.PLUGINS.values():
            self.assertTrue(rpg_tools.is_plugin_enabled(text, spec.name))

        status = rpg_tools.status(root, state_path=self.state_path)
        self.assertTrue(status["supported"])
        self.assertTrue(all(entry["active"] for entry in status["plugins"].values()))

        for key, spec in rpg_tools.PLUGINS.items():
            result = rpg_tools.toggle_plugin(
                root, key, False, state_path=self.state_path, backup_dir=self.backup_dir
            )
            self.assertTrue(result["ok"], result)
            self.assertFalse(result["active"])
            self.assertFalse((js / "plugins" / spec.filename).exists())

        # The untouched original plugins.js is restored after the last plugin.
        self.assertEqual((js / "plugins.js").read_bytes(), original)

    def test_plugins_js_backup_and_restore(self) -> None:
        root, js = self.make_mv_game()
        original = 'var $plugins =\n[\n    {"name":"SomeGamePlugin","status":true,"description":"x","parameters":{}}\n];\n'
        self.write(js / "plugins.js", original)

        rpg_tools.toggle_plugin(
            root, "hide_textbox", True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        backups = list(self.backup_dir.rglob("plugins.js.bak"))
        self.assertEqual(len(backups), 1)
        self.assertEqual(backups[0].read_text(encoding="utf-8"), original)

        rpg_tools.toggle_plugin(
            root, "hide_textbox", False, state_path=self.state_path, backup_dir=self.backup_dir
        )
        restored = (js / "plugins.js").read_text(encoding="utf-8")
        self.assertEqual(restored, original)
        self.assertIn("SomeGamePlugin", restored)

    def test_idempotent_enable_and_disable(self) -> None:
        root, js = self.make_mv_game()
        first = rpg_tools.toggle_plugin(
            root, "no_alt_skip", True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        after_first = (js / "plugins.js").read_bytes()
        second = rpg_tools.toggle_plugin(
            root, "no_alt_skip", True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertTrue(first["ok"])
        self.assertTrue(second["ok"])
        self.assertTrue(second["active"])
        self.assertIn("already", second["message"].lower())
        self.assertEqual((js / "plugins.js").read_bytes(), after_first)

        off_first = rpg_tools.toggle_plugin(
            root, "no_alt_skip", False, state_path=self.state_path, backup_dir=self.backup_dir
        )
        off_second = rpg_tools.toggle_plugin(
            root, "no_alt_skip", False, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertTrue(off_first["ok"])
        self.assertTrue(off_second["ok"])
        self.assertFalse(off_second["active"])

    def test_preserves_cp932_encoding(self) -> None:
        root, js = self.make_mv_game("cp932")
        original_text = (
            "var $plugins =\n[\n"
            '    {"name":"GameTitle","status":true,"description":"ゲーム","parameters":{}}\n'
            "];\n"
        )
        self.write_bytes(js / "plugins.js", original_text.encode("cp932"))

        rpg_tools.toggle_plugin(
            root, "hide_textbox", True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        raw = (js / "plugins.js").read_bytes()
        decoded = raw.decode("cp932")
        self.assertIn("Migaki_HideTextbox", decoded)
        self.assertIn("ゲーム", decoded)
        self.assertNotIn(b"\xef\xbb\xbf", raw)

        rpg_tools.toggle_plugin(
            root, "hide_textbox", False, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertEqual((js / "plugins.js").read_bytes(), original_text.encode("cp932"))

    def test_preserves_utf8_bom(self) -> None:
        root, js = self.make_mv_game("bom")
        original = b"\xef\xbb\xbf" + b"var $plugins =\n[\n];\n"
        self.write_bytes(js / "plugins.js", original)

        rpg_tools.toggle_plugin(
            root, "save_slots_100", True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        raw = (js / "plugins.js").read_bytes()
        self.assertTrue(raw.startswith(b"\xef\xbb\xbf"))
        self.assertIn("Migaki_SaveSlots100", raw.decode("utf-8-sig"))

        rpg_tools.toggle_plugin(
            root, "save_slots_100", False, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertEqual((js / "plugins.js").read_bytes(), original)

    def test_detects_and_replaces_legacy_anishade_plugin(self) -> None:
        root, js = self.make_mv_game("legacy")
        self.write(
            js / "plugins.js",
            'var $plugins = [{"name":"AniShade_HideTextbox","status":true,'
            '"description":"AniShade","parameters":{}}];\n',
        )
        self.write(js / "plugins" / "AniShade_HideTextbox.js", "// legacy plugin")

        status = rpg_tools.status(root, state_path=self.state_path)
        self.assertTrue(status["plugins"]["hide_textbox"]["active"])

        result = rpg_tools.toggle_plugin(
            root, "hide_textbox", True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertTrue(result["ok"])
        self.assertTrue(result["active"])
        self.assertFalse((js / "plugins" / "AniShade_HideTextbox.js").exists())
        self.assertTrue((js / "plugins" / "Migaki_HideTextbox.js").is_file())
        text = (js / "plugins.js").read_text(encoding="utf-8")
        self.assertFalse(rpg_tools.is_plugin_enabled(text, "AniShade_HideTextbox"))
        self.assertTrue(rpg_tools.is_plugin_enabled(text, "Migaki_HideTextbox"))

        # Disabling again removes the migrated plugin and leaves nothing enabled.
        rpg_tools.toggle_plugin(
            root, "hide_textbox", False, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertFalse(rpg_tools.status(root, state_path=self.state_path)["plugins"]["hide_textbox"]["active"])

    def test_disable_incompatible_mv_save_plugin_on_mz(self) -> None:
        root, js = self.make_mz_game()
        self.write(
            js / "plugins" / "CustomizeMaxSaveFile.js",
            "/*:\n * @target MV\n */\n"
            "DataManager.saveGlobalInfo = function() { this._globalInfo = null; };\n",
        )
        self.write(
            js / "plugins.js",
            'var $plugins = [{"name":"CustomizeMaxSaveFile","status":true,'
            '"description":"legacy MV save plugin","parameters":{}}];\n',
        )

        result = rpg_tools.toggle_plugin(
            root, "save_slots_100", True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertTrue(result["ok"])
        self.assertIn("CustomizeMaxSaveFile", result["disabled_incompatible"])
        text = (js / "plugins.js").read_text(encoding="utf-8")
        self.assertFalse(rpg_tools.is_plugin_enabled(text, "CustomizeMaxSaveFile"))
        self.assertTrue(rpg_tools.is_plugin_enabled(text, "Migaki_SaveSlots100"))

        # MV games must not have their plugins touched by this guard.
        mv_root, mv_js = self.make_mv_game("mv-guard")
        self.write(
            mv_js / "plugins" / "CustomizeMaxSaveFile.js",
            "/*:\n * @target MV\n */\nDataManager.saveGlobalInfo = function() { this._globalInfo = null; };\n",
        )
        self.write(
            mv_js / "plugins.js",
            'var $plugins = [{"name":"CustomizeMaxSaveFile","status":true,"description":"x","parameters":{}}];\n',
        )
        mv_result = rpg_tools.toggle_plugin(
            mv_root, "save_slots_100", True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertEqual(mv_result["disabled_incompatible"], [])

    def test_package_json_inspection_and_repair(self) -> None:
        root, _js = self.make_mv_game("package")
        self.write(root / "www" / "index.html", "<html></html>")
        self.write(
            root / "package.json",
            json.dumps(
                {
                    "name": "game",
                    "main": "www/index.html",
                    "chromium-args": ["--disable-gpu"],
                    "js-flags": "--harmony --harmony-destructuring --expose-gc",
                    "window": {
                        "title": "My Great Game",
                        "width": "816",
                        "height": "624",
                        "icon": "icon/icon.png",
                    },
                }
            ),
        )

        issues = rpg_tools.inspect_package_json(root)
        self.assertTrue(issues)
        joined = "\n".join(issues).lower()
        self.assertIn("name", joined)
        self.assertIn("autoplay", joined)
        self.assertIn("obsolete v8", joined)

        result = rpg_tools.fix_package_json(root, backup_dir=self.backup_dir)
        self.assertTrue(result["ok"], result)
        self.assertIn("package.json", result["touched"])
        self.assertIn(rpg_tools.COMPAT_SHIM_FILE, result["touched"])
        self.assertTrue((root / rpg_tools.COMPAT_SHIM_FILE).is_file())

        package = json.loads((root / "package.json").read_text(encoding="utf-8"))
        self.assertNotEqual(package["name"].lower(), "game")
        self.assertIn("--autoplay-policy=no-user-gesture-required", package["chromium-args"])
        self.assertEqual(package["js-flags"], "--expose-gc")
        self.assertEqual(package["inject_js_start"], rpg_tools.COMPAT_SHIM_FILE)
        self.assertEqual(package["window"]["width"], 816)
        self.assertEqual(package["window"]["height"], 624)
        self.assertNotIn("icon", package["window"])
        self.assertEqual(rpg_tools.inspect_package_json(root), [])

        # A second pass is a no-op.
        again = rpg_tools.fix_package_json(root)
        self.assertTrue(again["ok"])
        self.assertEqual(again["fixes"], [])

    def test_recognises_legacy_anishade_compat_shim(self) -> None:
        root, _js = self.make_mv_game("legacy-shim")
        self.write(root / "www" / "index.html", "<html></html>")
        self.write(root / rpg_tools.LEGACY_COMPAT_SHIM_FILE, "// legacy shim")
        self.write(
            root / "package.json",
            json.dumps(
                {
                    "name": "LegacyShimGame",
                    "main": "www/index.html",
                    "chromium-args": "--autoplay-policy=no-user-gesture-required",
                    "inject_js_start": rpg_tools.LEGACY_COMPAT_SHIM_FILE,
                    "window": {"title": "Legacy", "width": 816, "height": 624},
                }
            ),
        )
        issues = rpg_tools.inspect_package_json(root)
        self.assertFalse(any("compat" in issue.lower() for issue in issues), issues)

        result = rpg_tools.fix_package_json(root)
        self.assertTrue(result["ok"])
        self.assertNotIn(rpg_tools.COMPAT_SHIM_FILE, result["touched"])
        self.assertFalse((root / rpg_tools.COMPAT_SHIM_FILE).exists())

    def test_status_toggle_and_apply_are_json_serialisable(self) -> None:
        root, _js = self.make_mv_game("json")
        before = rpg_tools.status(root, game_id="my-game", state_path=self.state_path)
        json.dumps(before)
        self.assertIsInstance(before["supported"], bool)
        self.assertIsInstance(before["package_issues"], list)
        self.assertIsInstance(before["package_fixed"], bool)

        toggled = rpg_tools.toggle_plugin(
            root,
            "hide_textbox",
            True,
            game_id="my-game",
            state_path=self.state_path,
            backup_dir=self.backup_dir,
        )
        json.dumps(toggled)
        self.assertIn("disabled_incompatible", toggled)

        fixed = rpg_tools.apply_package_fixes(
            root, game_id="my-game", backup_dir=self.backup_dir, state_path=self.state_path
        )
        json.dumps(fixed)
        self.assertTrue(fixed["ok"])

        after = rpg_tools.status(root, game_id="my-game", state_path=self.state_path)
        json.dumps(after)
        self.assertTrue(after["package_fixed"])
        self.assertTrue(after["plugins"]["hide_textbox"]["active"])


# ---------------------------------------------------------------------------
# Ren'Py
# ---------------------------------------------------------------------------

class RenpyFindGameDirTests(TempDirTestCase):
    def test_resolves_root_game_dir_launchers_and_lib_paths(self) -> None:
        root, game = self.make_renpy_game("find")

        self.assertEqual(renpy_tools.find_game_dir(root), game)
        self.assertEqual(renpy_tools.find_game_dir(game), game)

        sh = self.write(root / "find.sh", "#!/bin/sh\n")
        self.assertEqual(renpy_tools.find_game_dir(sh), game)

        exe = self.write(root / "find.exe", "MZ")
        self.assertEqual(renpy_tools.find_game_dir(exe), game)

        lib_python = self.write(root / "lib" / "py3-linux-x86_64" / "python", "ELF")
        self.assertEqual(renpy_tools.find_game_dir(lib_python), game)

        nested = self.write(root / "lib" / "linux-x86_64" / "find", "ELF")
        self.assertEqual(renpy_tools.find_game_dir(nested), game)

        self.assertIsNone(renpy_tools.find_game_dir(self.tmp / "nope"))


class RenpyTextboxTests(TempDirTestCase):
    def test_source_is_complete(self) -> None:
        source = renpy_tools.TEXTBOX_PLUGIN_SOURCE
        self.assertGreater(len(source), 100_000)
        self.assertGreater(source.count("\n"), 2_000)
        self.assertTrue(source.startswith("# Migaki"))
        self.assertIn("init 1100 python in anishade_tb:", source)
        self.assertIn("screen anishade_textbox_editor():", source)
        self.assertIn("screen anishade_tb_launcher():", source)
        self.assertIn("class _AniShadeBarValue", source)
        self.assertTrue(source.rstrip().endswith("action Function(anishade_tb.open_editor)"))
        self.assertNotIn("@@TEXTBOX", source)

    def test_install_uninstall_removes_rpyc_and_rpyb(self) -> None:
        root, game = self.make_renpy_game("textbox")

        result = renpy_tools.toggle_textbox(
            root, True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertTrue(result["ok"], result)
        self.assertTrue(result["active"])
        plugin = game / renpy_tools.TEXTBOX_PLUGIN_FILENAME
        self.assertTrue(plugin.is_file())
        self.assertEqual(plugin.read_text(encoding="utf-8"), renpy_tools.TEXTBOX_PLUGIN_SOURCE)

        self.write(game / renpy_tools.TEXTBOX_COMPILED_FILENAME, "compiled")
        self.write(game / f"{renpy_tools.TEXTBOX_PLUGIN_NAME}.rpyb", "bytecode")

        result = renpy_tools.toggle_textbox(
            root, False, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertTrue(result["ok"])
        self.assertFalse(result["active"])
        self.assertFalse(plugin.exists())
        self.assertFalse((game / renpy_tools.TEXTBOX_COMPILED_FILENAME).exists())
        self.assertFalse((game / f"{renpy_tools.TEXTBOX_PLUGIN_NAME}.rpyb").exists())

    def test_handles_legacy_anishade_textbox(self) -> None:
        root, game = self.make_renpy_game("legacy-textbox")
        legacy_rpy = self.write(game / renpy_tools.LEGACY_TEXTBOX_PLUGIN_FILENAME, "# old editor")
        legacy_rpyc = self.write(game / renpy_tools.LEGACY_TEXTBOX_COMPILED_FILENAME, "compiled")

        status = renpy_tools.status(root, state_path=self.state_path)
        self.assertTrue(status["textbox"]["active"])

        enabled = renpy_tools.toggle_textbox(
            root, True, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertTrue(enabled["active"])
        self.assertFalse(legacy_rpy.exists())
        self.assertFalse(legacy_rpyc.exists())
        self.assertTrue((game / renpy_tools.TEXTBOX_PLUGIN_FILENAME).is_file())

        self.write(game / renpy_tools.TEXTBOX_COMPILED_FILENAME, "compiled")
        disabled = renpy_tools.toggle_textbox(
            root, False, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertFalse(disabled["active"])
        self.assertFalse((game / renpy_tools.TEXTBOX_PLUGIN_FILENAME).exists())
        self.assertFalse((game / renpy_tools.TEXTBOX_COMPILED_FILENAME).exists())

    def test_disabling_legacy_only_install_cleans_artifacts(self) -> None:
        root, game = self.make_renpy_game("legacy-only")
        legacy_rpy = self.write(game / renpy_tools.LEGACY_TEXTBOX_PLUGIN_FILENAME, "# old")
        legacy_rpyc = self.write(game / renpy_tools.LEGACY_TEXTBOX_COMPILED_FILENAME, "compiled")

        result = renpy_tools.toggle_textbox(
            root, False, state_path=self.state_path, backup_dir=self.backup_dir
        )
        self.assertTrue(result["ok"])
        self.assertFalse(result["active"])
        self.assertFalse(legacy_rpy.exists())
        self.assertFalse(legacy_rpyc.exists())


class RenpyDetectorTests(TempDirTestCase):
    def test_detects_settings_in_rpy(self) -> None:
        root, game = self.make_renpy_game("detect-rpy")
        self.write(
            game / "screens.rpy",
            'screen preferences():\n'
            '    text "Textbox Opacity"\n'
            "    $ persistent.textbox_opacity = 0.5\n"
            "    $ persistent.dialogue_font = \"font.ttf\"\n",
        )
        settings = renpy_tools.detect_existing_textbox_settings(root)
        self.assertTrue(settings.detected)
        self.assertIn("box_opacity", settings.categories)
        self.assertIn("font", settings.categories)
        self.assertTrue(settings.evidence)
        json.dumps(settings.categories)

    def test_detects_settings_in_rpy_and_rpyc_and_rpa(self) -> None:
        # .rpyc (legacy raw zlib stream)
        root_c, game_c = self.make_renpy_game("detect-rpyc")
        raw = zlib.compress(
            b"persistent Preference textbox_opacity font size Dialogue Font Text Color"
        )
        self.write_bytes(game_c / "screens.rpyc", raw)
        settings_c = renpy_tools.detect_existing_textbox_settings(root_c)
        self.assertTrue(settings_c.detected)
        self.assertIn("box_opacity", settings_c.categories)
        self.assertIn("font_size", settings_c.categories)

        # .rpa (synthetic RPA-3.0 archive containing screens.rpy)
        root_r, game_r = self.make_renpy_game("detect-rpa")
        body = (
            b'screen preferences():\n'
            b'    $ persistent.textbox_opacity = 0.5\n'
            b'    text "Text Color"\n'
        )
        self.write_bytes(
            game_r / "archive.rpa",
            self.build_rpa({"screens.rpy": body}),
        )
        settings_r = renpy_tools.detect_existing_textbox_settings(root_r)
        self.assertTrue(settings_r.detected)
        self.assertIn("box_opacity", settings_r.categories)

    def build_rpa(self, files: dict[str, bytes]) -> bytes:
        """Build a minimal valid RPA-3.0 archive with a zero XOR key."""
        header_len = len(b"RPA-3.0 ") + 16 + 1 + 8 + 1
        probe = zlib.compress(
            pickle.dumps({name: [(0, len(payload), b"")] for name, payload in files.items()}, protocol=2)
        )
        data_start = header_len + len(probe)
        index = {}
        cursor = data_start
        for name, payload in files.items():
            index[name] = [(cursor, len(payload), b"")]
            cursor += len(payload)
        compressed_index = zlib.compress(pickle.dumps(index, protocol=2))
        self.assertEqual(len(compressed_index), len(probe))
        header = b"RPA-3.0 %016x %08x\n" % (header_len, 0)
        return header + compressed_index + b"".join(files.values())


class RenpyUrmTests(TempDirTestCase):
    def make_urm_zip(self, name: str = "urm.zip", payload: bytes | None = None) -> Path:
        payload = payload or (b"RPA-3.0 " + b"\x00" * 4096)
        archive = self.tmp / name
        with zipfile.ZipFile(archive, "w") as handle:
            handle.writestr("readme.txt", "Universal Ren'Py Mod")
            handle.writestr(renpy_tools.URM_FILENAME, payload)
        return archive

    def test_extract_cache_install_uninstall(self) -> None:
        root, game = self.make_renpy_game("urm")
        archive = self.make_urm_zip()
        payload = renpy_tools.extract_rpa(archive)
        self.assertTrue(payload.startswith(b"RPA-3.0 "))

        release = renpy_tools.UrmRelease(
            version="7.2.1", version_id=1, url="https://example.invalid/urm.zip"
        )
        cached = renpy_tools.cache_from_archive(archive, release, cache_dir=self.cache_dir)
        self.assertEqual(cached.version, "7.2.1")
        self.assertTrue(cached.rpa_path.is_file())
        self.assertEqual(renpy_tools.newest_cached(self.cache_dir).version, "7.2.1")
        self.assertEqual(renpy_tools.verified_rpa(cached), cached.rpa_path)

        result = renpy_tools.toggle_urm(
            root,
            True,
            state_path=self.state_path,
            cache_dir=self.cache_dir,
            backup_dir=self.backup_dir,
            allow_network=False,
        )
        self.assertTrue(result["ok"], result)
        self.assertTrue(result["active"])
        installed = game / renpy_tools.URM_FILENAME
        self.assertTrue(installed.is_file())
        self.assertEqual(installed.read_bytes(), payload)

        status = renpy_tools.status(root, state_path=self.state_path, cache_dir=self.cache_dir)
        self.assertTrue(status["urm"]["active"])
        self.assertEqual(status["urm"]["cached_version"], "7.2.1")

        removed = renpy_tools.toggle_urm(
            root,
            False,
            state_path=self.state_path,
            cache_dir=self.cache_dir,
            backup_dir=self.backup_dir,
            allow_network=False,
        )
        self.assertTrue(removed["ok"])
        self.assertFalse(removed["active"])
        self.assertFalse(installed.exists())

    def test_offline_without_cache_does_not_touch_network(self) -> None:
        root, game = self.make_renpy_game("urm-offline")
        result = renpy_tools.toggle_urm(
            root,
            True,
            state_path=self.state_path,
            cache_dir=self.tmp / "empty-cache",
            backup_dir=self.backup_dir,
            allow_network=False,
        )
        self.assertFalse(result["ok"])
        self.assertFalse(result["active"])
        self.assertIn("not cached", result["message"].lower())
        self.assertFalse((game / renpy_tools.URM_FILENAME).exists())

    def test_invalid_archives_are_rejected(self) -> None:
        with self.assertRaises(renpy_tools.RenpyModError):
            renpy_tools.extract_rpa(self.tmp / "missing.zip")

        bad_zip = self.tmp / "bad.zip"
        with zipfile.ZipFile(bad_zip, "w") as handle:
            handle.writestr("note.txt", "no archive here")
        with self.assertRaises(renpy_tools.RenpyModError):
            renpy_tools.extract_rpa(bad_zip)

        bad_header = self.make_urm_zip("bad-header.zip", payload=b"NOT-RPA" + b"\x00" * 100)
        with self.assertRaises(renpy_tools.RenpyModError):
            renpy_tools.extract_rpa(bad_header)


class RenpyHighLevelTests(TempDirTestCase):
    def test_status_and_toggles_are_json_serialisable(self) -> None:
        root, game = self.make_renpy_game("json-renpy")
        self.write(
            game / "screens.rpy",
            "screen preferences():\n    $ persistent.textbox_opacity = 0.6\n",
        )

        status = renpy_tools.status(
            root, game_id="rp-json", state_path=self.state_path, cache_dir=self.cache_dir
        )
        json.dumps(status)
        self.assertTrue(status["supported"])
        self.assertEqual(status["game_dir"], str(game))
        self.assertFalse(status["urm"]["active"])
        self.assertTrue(status["textbox"]["existing_settings"]["detected"])
        self.assertIsInstance(status["textbox"]["existing_settings"]["categories"], list)

        textbox = renpy_tools.toggle_textbox(
            root, True, game_id="rp-json", state_path=self.state_path, backup_dir=self.backup_dir
        )
        json.dumps(textbox)
        self.assertTrue(textbox["ok"])
        self.assertTrue(textbox["active"])

        urm = renpy_tools.toggle_urm(
            root,
            True,
            game_id="rp-json",
            state_path=self.state_path,
            cache_dir=self.tmp / "empty-cache",
            backup_dir=self.backup_dir,
            allow_network=False,
        )
        json.dumps(urm)
        self.assertFalse(urm["ok"])

        textbox_off = renpy_tools.toggle_textbox(
            root, False, game_id="rp-json", state_path=self.state_path, backup_dir=self.backup_dir
        )
        json.dumps(textbox_off)
        self.assertFalse(textbox_off["active"])

        state = json.loads(self.state_path.read_text(encoding="utf-8"))
        self.assertIn("renpy", state)
        self.assertIn("rp-json", state["renpy"])

    def test_unsupported_directory_returns_safe_results(self) -> None:
        status = renpy_tools.status(self.tmp / "plain", state_path=self.state_path)
        json.dumps(status)
        self.assertFalse(status["supported"])
        self.assertEqual(status["game_dir"], "")
        self.assertFalse(status["urm"]["active"])
        self.assertFalse(status["textbox"]["active"])

        result = renpy_tools.toggle_textbox(self.tmp / "plain", True, state_path=self.state_path)
        json.dumps(result)
        self.assertFalse(result["ok"])
        self.assertFalse(result["active"])


if __name__ == "__main__":
    unittest.main()
