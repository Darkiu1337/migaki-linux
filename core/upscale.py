"""Per-game upscale profile: the resolution a game really renders at, and what
the CuNNy 2x filter does with it.

Discovery has two layers, cheapest first:

  A. runtime (universal) — gamescope prints
     `MIGAKI_UPSCALE input=… cnn=… out=…` when the filter engages, and
     scripts/gamescope-migaki.sh feeds that line to `upscale-note`.
  B. engine config (where a readable source exists) — RPG Maker MV/MZ via
     SRD_GameUpgrade's "Game Resolution" or `package.json`'s `window`.

The verdict compares the network's output (input x2, fixed by the model) with
the presented resolution: `exact` when 2x lands on it, `downscale` when the
network overshoots, `upscale` when the compositor stretches after the network,
and `disabled` when the filter never engaged because the game already fills the
output on its own.
"""
from __future__ import annotations

import datetime
import glob
import json
import os
import re
import subprocess

from . import paths, store, system

VERDICTS = ("exact", "downscale", "upscale", "disabled")
DEFAULT_MONITOR = (1920, 1080)

# What the packaged gamescope can run (`-F`). `cunny` stays the default (4x16-NVL).
FILTERS = (
    ("cunny", "CuNNy 4x16-NVL (Balanced)"),
    ("cunny-4x12", "CuNNy 4x12-NVL (Light)"),
    ("cunny-4x24", "CuNNy 4x24-NVL (Sharp)"),
    ("cunny-8x32", "CuNNy 8x32-NVL (Ultra)"),
    ("anime4k", "Anime4K 2x CNN UL"),
    ("fsr", "AMD FSR 1.0"),
    ("nis", "NVIDIA Image Scaling"),
    ("linear", "Bilinear"),
    ("nearest", "Nearest Neighbor"),
    ("pixel", "Pixel (Integer)"),
)
FILTER_NAMES = tuple(name for name, _ in FILTERS)
FILTER_LABELS = dict(FILTERS)
DEFAULT_FILTER = "cunny"


def normalize_filter(name):
    """A selectable upscaler name, falling back to the default."""
    candidate = (name or "").strip().lower()
    if candidate == "cunny-4x16":
        return DEFAULT_FILTER
    return candidate if candidate in FILTER_LABELS else DEFAULT_FILTER


def filter_for(gid):
    """The upscaler stored for a game (`cunny` when none was chosen)."""
    return normalize_filter((load().get(gid) or {}).get("filter"))


def load():
    """The stored profiles, keyed by game id."""
    return store.load_json(paths.UPSCALE_JSON, {"games": {}}).get("games", {})


def save(games):
    store.save_json(paths.UPSCALE_JSON, {"games": games})


def _size(text):
    """"WxH" -> (w, h); None when it is not a positive size."""
    try:
        w, h = str(text or "").strip().lower().split("x", 1)
        w, h = int(w), int(h)
    except (ValueError, AttributeError):
        return None
    return (w, h) if w > 0 and h > 0 else None


def _monitor_from_hyprctl():
    try:
        raw = subprocess.run(
            ["hyprctl", "monitors", "-j"],
            capture_output=True, text=True, timeout=5,
        ).stdout
        monitors = json.loads(raw)
    except (OSError, ValueError, subprocess.SubprocessError):
        return None
    if not isinstance(monitors, list):
        return None
    for focused_only in (True, False):
        for mon in monitors:
            if not isinstance(mon, dict):
                continue
            if focused_only and not mon.get("focused"):
                continue
            size = _size(f"{mon.get('width')}x{mon.get('height')}")
            if size:
                return size
    return None


def _monitor_from_xrandr():
    try:
        out = subprocess.run(
            ["xrandr", "--current"], capture_output=True, text=True, timeout=5,
        ).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    # Prefer primary connected output, else first active mode line (marked with *).
    primary = re.search(r"connected\s+primary\s+(\d+x\d+)\+", out)
    if primary:
        size = _size(primary.group(1))
        if size:
            return size
    for line in out.splitlines():
        if "*" in line:
            m = re.search(r"(\d+x\d+)", line)
            if m:
                size = _size(m.group(1))
                if size:
                    return size
    return None


def _monitor_from_drm():
    for d in sorted(glob.glob("/sys/class/drm/card*-*")):
        try:
            with open(os.path.join(d, "status"), encoding="utf-8") as f:
                if f.read().strip() != "connected":
                    continue
            en = os.path.join(d, "enabled")
            if os.path.isfile(en):
                with open(en, encoding="utf-8") as f:
                    if f.read().strip() != "enabled":
                        continue
            with open(os.path.join(d, "modes"), encoding="utf-8") as f:
                first = f.readline().strip()
            size = _size(first)
            if size:
                return size
        except OSError:
            continue
    return None


def monitor_size():
    """Focused monitor `(width, height)`: Hyprland -> xrandr -> DRM sysfs -> 1920x1080."""
    return (
        _monitor_from_hyprctl()
        or _monitor_from_xrandr()
        or _monitor_from_drm()
        or DEFAULT_MONITOR
    )


def default_render(mon=None):
    """Half the monitor: the largest base whose 2x output still fits."""
    w, h = mon or monitor_size()
    return f"{w // 2}x{h // 2}"


def engine_base(path, runner):
    """Resolution the engine itself is configured for ('960x720'), or ''."""
    if runner != "rpgmaker" or not path:
        return ""
    root = path if os.path.isdir(path) else os.path.dirname(path)
    for sub in ("www", ""):
        found = _plugins_resolution(os.path.join(root, sub, "js", "plugins.js"))
        if found:
            return found
    return _package_resolution(os.path.join(root, "package.json"))


def _plugins_resolution(file):
    try:
        with open(file, encoding="utf-8-sig", errors="replace") as f:
            raw = f.read()
        plugins = json.loads(raw[raw.index("["):].rstrip().rstrip(";"))
    except (OSError, ValueError):
        return ""
    if not isinstance(plugins, list):
        return ""
    for plugin in plugins:
        if not isinstance(plugin, dict) or plugin.get("name") != "SRD_GameUpgrade":
            continue
        params = plugin.get("parameters") or {}
        for key in ("Game Resolution", "Screen Resolution"):
            value = params.get(key)
            if isinstance(value, str) and value.strip():
                try:
                    value = json.loads(value)
                except ValueError:
                    continue
            if not isinstance(value, dict):
                continue
            size = _size(f"{value.get('Width')}x{value.get('Height')}")
            if size:
                return f"{size[0]}x{size[1]}"
    return ""


def _package_resolution(file):
    try:
        with open(file, encoding="utf-8-sig", errors="replace") as f:
            data = json.load(f)
    except (OSError, ValueError):
        return ""
    window = data.get("window") if isinstance(data, dict) else None
    if not isinstance(window, dict):
        return ""
    size = _size(f"{window.get('width')}x{window.get('height')}")
    return f"{size[0]}x{size[1]}" if size else ""


def profile(gid):
    """The full profile for a game, with `render`/`output` resolved."""
    game = store.load_games().get(gid) or {}
    saved = load().get(gid) or {}
    path = game.get("path", "")
    runner = game.get("runner", "")
    mon = monitor_size()
    detected = system.detect(path) if path else None
    base = engine_base(path, runner)
    return {
        "render": saved.get("render") or base or default_render(mon),
        "render_set": bool(saved.get("render_set")),
        "output": saved.get("output") or f"{mon[0]}x{mon[1]}",
        "filter": normalize_filter(saved.get("filter")),
        "observed_input": saved.get("observed_input", ""),
        "observed_cnn": saved.get("observed_cnn", ""),
        "verdict": saved.get("verdict", "disabled"),
        "scale": saved.get("scale", 0.0),
        "engine": (detected[0] if detected else "") or saved.get("engine", ""),
        "engine_base": base,
        "updated": saved.get("updated", ""),
        "gamescope_installed": os.access(paths.GAMESCOPE_BIN, os.X_OK),
    }


def recommend(prof, mon=None):
    """Return `{verdict, scale, cnn, note}` for an upscale profile."""
    mon = mon or monitor_size()
    mon_size = f"{mon[0]}x{mon[1]}"
    inp = _size(prof.get("observed_input"))
    cnn = _size(prof.get("observed_cnn"))
    render = prof.get("render") or default_render(mon)
    if inp and cnn:
        ratios = (cnn[0] / mon[0], cnn[1] / mon[1])
        if cnn == mon:
            verdict, scale = "exact", 1.0
            note = f"2x lands exactly on {mon_size}"
        elif max(ratios) > 1:
            verdict, scale = "downscale", max(ratios)
            note = f"reducing {scale:.2f}x: set the game to {default_render(mon)} for an exact 2x"
        else:
            verdict, scale = "upscale", min(ratios)
            note = f"stretching {1 / scale:.2f}x after the network"
    else:
        verdict, scale = "disabled", 0.0
        if inp or not prof.get("updated"):
            note = "not measured yet: launch once with 2x upscale enabled"
        else:
            note = (
                f"the filter never engaged: the game already fills {mon_size} on its own; "
                f"lower the in-game resolution to {default_render(mon)} to use it"
            )

    hints = []
    if prof.get("observed_input") == render:
        hints.append(f"base pinned to virtual mode {render}: change render size to move it")
    base = _size(prof.get("engine_base"))
    render_size = _size(render)
    if base and render_size and (render_size[0] < base[0] or render_size[1] < base[1]):
        hints.append(
            f"render {render} is below the engine's own resolution ({base[0]}x{base[1]}): "
            "the game cannot use it"
        )
    if hints:
        note = f"{note} — {'; '.join(hints)}"
    return {
        "verdict": verdict,
        "scale": round(scale, 4),
        "cnn": prof.get("observed_cnn", ""),
        "note": note,
    }


def note(gid, input=None, cnn=None, out=None, render=None, output=None):
    """Record what a run observed and return the new recommendation."""
    prof = profile(gid)
    entry = load().get(gid) or {}
    if input is None and cnn is None and out is None and render is None and output is None:
        entry["observed_input"] = ""
        entry["observed_cnn"] = ""
    if input is not None:
        entry["observed_input"] = input
    if cnn is not None:
        entry["observed_cnn"] = cnn
    if out is not None:
        entry["output"] = out
    if render is not None:
        entry["render"] = render
    if output is not None:
        entry["output"] = output
    entry["filter"] = prof["filter"]
    entry["engine"] = prof["engine"]
    entry.setdefault("render", prof["render"])
    entry.setdefault("output", prof["output"])
    entry["updated"] = _now()
    rec = recommend(dict(prof, **entry))
    entry["verdict"] = rec["verdict"]
    entry["scale"] = rec["scale"]
    games = load()
    games[gid] = entry
    save(games)
    return rec


def set_filter(gid, value):
    """Persist the upscaler for a game."""
    name = normalize_filter(value)
    games = load()
    entry = dict(games.get(gid) or {})
    if name == DEFAULT_FILTER:
        entry.pop("filter", None)
    else:
        entry["filter"] = name
    if entry:
        games[gid] = entry
    else:
        games.pop(gid, None)
    save(games)
    return entry


def set_render(gid, value):
    """Persist ('WxH') or clear ('') the explicit render override."""
    games = load()
    entry = dict(games.get(gid) or {})
    if value:
        entry["render"] = value
        entry["render_set"] = True
        entry["updated"] = _now()
    else:
        entry.pop("render", None)
        entry.pop("render_set", None)
    if entry:
        games[gid] = entry
    else:
        games.pop(gid, None)
    save(games)
    return entry


def _now():
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
