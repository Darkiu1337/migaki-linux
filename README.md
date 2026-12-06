# Migaki

**Migaki** (磨き, "polish") runs the **Anime4K Restore** CNN filters on Linux —
the Magpie-on-Windows look — without upscaling, capture tricks, or a compositor
in the middle. Each game renders normally; the filter processes every presented
frame through the **vkBasalt** Vulkan layer.

## Filter variants

Ten **Restore** networks ship: **S, M, L, Soft_S, Soft_M, Soft_L** and the much
larger **VL, UL, Soft_VL, Soft_UL** (S light … UL heaviest; *Soft* is tuned for
aliased or downscaled art). UL/VL are the heaviest tiers — measure them on your
GPU before daily use.

For **3D / rendered VNs**, where the Restore CNN has little to work with, three
**Clear** presets ship alongside them: **Clear** (sharpness), **Clear_Vivid**
(sharpness + saturation/contrast for washed-out art) and **Clear_AA** (SMAA +
sharpness) — built from vkBasalt effects plus one small color shader, on the
same launch path and per-game selection as a Restore variant.

## Gallery (Restore L, 1080p)

The effect is easier to notice while playing than in stills.

| Game | off | **Restore L** |
|---|---|---|
| Daily Lives of My Countryside (RPGMaker) | ![off](docs/assets/daily-off.png) | ![filtered](docs/assets/daily-filtered.png) |
| Useless Princess & the Village Renovation (RPGMaker) | ![off](docs/assets/princess-off.png) | ![filtered](docs/assets/princess-filtered.png) |
| Ochiru Hitozuma (KiriKiri/Proton) | ![off](docs/assets/ochiru-off.png) | ![filtered](docs/assets/ochiru-filtered.png) |

## Usage demo

[![Usage demo — filtered gameplay (Restore L)](docs/assets/usage-poster.jpg)](docs/assets/usage.mp4)

*Usage demo — filtered gameplay (Restore L).* Look for cleaner line art,
calmer gradients, and less compression noise — that is the whole effect.
The Restore chain never changes resolution. A separate, per-game opt-in 2x
upscaler exists (`migaki upscale <id>`); it is off unless you turn it on.

## Capabilities

* **Three runners** — Proton/Windows games (D3D9–12, Vulkan), RPGMaker folders
  (MV/MZ filtered; other engines redirect), and native Linux executables
  (Vulkan direct, OpenGL via Zink).
* **32-bit D3D titles filter too** — the Proton runner defaults to Wine new
  WoW64, so 32-bit games present a 64-bit Vulkan swapchain the layer can hook
  (opt out per game with `wow64=0` if a title refuses it).
* **Per-game library** (TUI + Omarchy-native C++ Qt Quick GUI sharing one JSON
  store): variant, GPU, fps cap, overlay, locale, prefix mode, a **shader
  on/off switch**, the optional 2x upscale, and per-runner tools.
* **Per-runner game tools (ported from AniShade)** — instant toggles right on
  the game's **Runner Tools** tab with automatic backup/restore:
  * **RPG Maker MV/MZ**: `Migaki_HideTextbox.js` (`H` to hide/show textbox),
    `Migaki_NoAltSkip.js` (stops `Alt` / `Alt+Tab` / `Alt+Enter` from skipping
    dialogue while keeping `Ctrl`), `Migaki_SaveSlots100.js` (100 manual save
    slots + MZ `_globalInfo` crash guard), plus `package.json` compatibility
    checks and repairs.
  * **Ren'Py (Native Linux & Proton)**: **Universal Ren'Py Mod (URM)**
    (`game/0x52_URM.rpa`, downloaded once from `0x52.dev` and cached locally),
    **Live Textbox Editor** (`game/zz_migaki_textbox.rpy`, press `Shift+T` /
    `F8` in-game, with static `.rpy`/`.rpyc`/`.rpa` pre-install conflict scan),
    and per-game `RENPY_RENDERER` override.
* **A/B comparison** — the unfiltered launch withholds the layer, the overlay
  and the upscale wrapper, so the loader never sees vkBasalt and the frame is
  a plain single-pass render.
* **Optional 2x upscale** (per game, off by default) — a gamescope built from
  the pinned fork in `gamescope/` runs the game at its own resolution and
  doubles it. The upscaler is chosen per game: four CuNNy networks ship with
  the fork (4x12/4x16/4x24/8x32-NVL, `cunny` = 4x16) plus gamescope's own
  `anime4k`, `fsr`, `nis`, `linear`, `nearest` and `pixel` filters. Each game
  keeps a profile in `~/.config/migaki/upscale.json` with the upscaler, the
  resolution it really renders at and a verdict (`exact`, `downscale`,
  `upscale`, `disabled`); `migaki upscale <id>` shows it and toggles the flag,
  and the editor's **Visuals** tab picks the upscaler and can pin the render
  size explicitly. The gamescope build is part of `install.sh` and stays out of
  the way when it is missing. Limits: `docs/limits.md`.
* **GPU-aware** — an explicit GPU pick is honored; `auto` prefers the GPU that
  drives the active output (what you want on a hybrid laptop); set
  `MIGAKI_FORCE_GPU=1` to force the display renderer instead.
* **Frame caps everywhere** — DXVK on Proton, MangoHud elsewhere; optional
  overlay readout.
* **Wine prefixes** — one shared prefix by default, per-game opt-in.
* **Game locale selection** (Proton/native) for titles that need it (e.g.
  Japanese VNs).
* **VN translation** (Proton) — a per-game DeepL toggle that hooks dialogue and
  translates it live into a Luna-style textbox, composed with the filter in one
  launch. The hook transport is chosen automatically: **Textractor** for
  GDI/engine VNs (x86/x64 by the exe's PE bitness), a **CDP DOM hook** for
  Electron/TyranoScript bundles, and an **injected page hook** for RPGMaker
  MV/MZ. Textractor stays hidden — our window is the only interface — and the
  textbox **Top** width works on Hyprland, KDE, X11 and (via a bundled Shell
  extension) GNOME, always by changing stacking only (never focusing or moving
  the pointer). An optional auto-built **name glossary** and **context
  injection** keep names consistent and resolve pronouns across lines.
  Details: `docs/translate.md`.
* **Theme & language** — the Qt Quick GUI follows Omarchy's live palette
  (`~/.local/state/omarchy/current/theme/colors.toml`, light and dark),
  Hyprland's `decoration:rounding` via its event socket, and Omarchy's language
  (`~/.config/omarchy/language`, shipping English and `pt-BR`). Without Omarchy
  it falls back cleanly to a dark palette.
* **Settings** (top bar) — a per-app GUI font (defaults to your monospace
  font), a Proton picker over the common `compatibilitytools.d` folders
  (UMU-Proton is always available), and a **Refresh GPUs** button.
* **Background detection** — GPU enumeration and game-icon extraction run off
  the UI thread; the GPU list is cached and invalidated automatically by a
  cheap hardware fingerprint when a GPU is added, removed, or swapped.

## Game detection

Marker-based engine sniffing pre-selects the runner, and **Detect resolves the
real launch target**: a native Ren'Py distro is pointed at its Linux `.sh`
launcher (never the Windows `.exe`), rpgmaker at the game folder, and a Windows
build at its main `.exe`. A Windows `.exe` picked under the native runner is
caught — a Ren'Py title without a Linux runtime is routed to Proton
automatically, and anything else warns with a one-click switch. See
`docs/limits.md`.

## Install

```sh
git clone https://github.com/Darkiu1337/migaki-linux.git && cd migaki-linux
./install.sh                 # everything, no questions: deps, GUI, vkBasalt, Proton,
                             # RPGMaker, shaders, translation, textbox Top, the
                             # CuNNy upscale gamescope, symlinks, entries
./install.sh --ask           # same, but confirm each optional piece
./install.sh --check-only    # audit only (no changes)
./install.sh --dry-run       # show what would be installed
migaki                       # TUI  |  migaki-gui  # Qt Quick GUI
```

Per-distro package names and prerequisites: `requirements.md`. A working Vulkan
**driver + loader** is assumed — the installer does not install graphics
drivers. `install.sh` compiles the native C++ Qt Quick GUI in `gui/` via CMake,
then installs `~/.local/bin/migaki-gui` as a small wrapper (`MIGAKI_ROOT`) plus
the `migaki` symlink (`vn-launch` / `vn-textbox` / `vn-translate` with
translation support) and adds that directory to your shell `PATH`. One shared
Wine prefix lives under `~/.local/share/migaki/prefixes/`; personal defaults in
`~/.config/migaki/config.json`. Run `./uninstall.sh` to remove the deployed
pieces again (shaders, symlinks, desktop entries, GNOME extension, caches) — it
never touches your game library or config.

### GUI Shortcuts

| Key | Action |
|---|---|
| `Space` | Launch or stop selected game |
| `U` | Launch unfiltered A/B comparison |
| `N` | Add a new game |
| `/` | Search library |
| `Up` / `Down` | Select previous / next game |
| `1` – `4` | Switch detail tab (Visuals, Runner Tools, System, Logs) |
| `D` | Open System Doctor |
| `,` | Open Settings |
| `?` | Show or hide shortcuts overlay |
| `Q` | Quit |

## Troubleshooting

```sh
migaki doctor            # audit the whole chain (filter, runners, translation, GUI)
migaki-gui --diagnose    # checkout root, python, theme dir, bridge log, then --self-test
migaki-gui --self-test   # spawn the bridge and print the snapshot it reports
```

Bridge stderr is appended to `~/.cache/migaki/gui.log`. Set
`MIGAKI_DEBUG=1` to keep the runner shell traces in the launch log.

## Layout

* `scripts/` — TUI + per-runner launchers (`proton`, `rpgmaker`, `native`) and
  `gamescope-migaki.sh` (the optional 2x upscale launcher)
* `core/` — Qt-free shared Python library: store, pure-Python engine detection
  (`detect.py`), command building, process mgmt, icons, upscale profiles, and
  per-runner tools (`tools_rpgmaker.py`, `tools_renpy.py`). `python3 -m core`
  exposes a unified JSON/CLI surface shared by GUI, TUI, and wrappers.
* `gamescope/` — provenance of the gamescope fork that carries the CuNNy
  filter: pinned base, patches, shader sources, `build.sh` (see
  `gamescope/README.md`)
* `gui/` — Omarchy-native C++ / Qt Quick (QML) frontend built with CMake
  (`src/` window/components/dialogs/theme/translator/portal file picker,
  `src/i18n/` catalogs, `tests/` QtTest offscreen suite)
* `tests/` — Python unit tests for `core/` (`test_core.py`, `test_tools.py`)
* `translate/` — VN translation: hook launcher, DeepL bridge, Luna-style textbox
  (`bridge-fixed/` holds the prebuilt bridge DLLs)
* `shaders/` — ported `.fx` files + `gen_restore_fx.py` port generator
* `docs/` — `limits.md` (constraints), `translate.md` (VN translation manual),
  `assets/` (gallery + usage video)

## Attributions

* Anime4K algorithm, shaders and trained weights by **bloc97** (MIT):
  https://github.com/bloc97/Anime4K
* Port structure follows Magpie's HLSL effects by **Blinue**:
  https://github.com/Blinue/Magpie
* Run-time filtering uses **vkBasalt** by DadSchoorse and contributors:
  https://github.com/DadSchoorse/vkBasalt
* RPGMaker support wraps **rpgmaker-linux** by bakustarver (opt-in install):
  https://github.com/bakustarver/rpgmakermlinux-cicpoffs
* Windows games launch through **umu-launcher** by Open-Wine-Components
  (`umu-run` backend): https://github.com/Open-Wine-Components/umu-launcher
* Verified Proton is **Proton-CachyOS** by the CachyOS team (a safe verified
  build; 32-bit D3D now filters through Wine new WoW64, the runner default):
  https://github.com/CachyOS/proton-cachyos
* D3D8/9/10/11 reach Vulkan through **DXVK** by doitsujin:
  https://github.com/doitsujin/dxvk
* D3D12 reaches Vulkan through **VKD3D-Proton** by HansKristian-Work:
  https://github.com/HansKristian-Work/vkd3d-proton
* Proton games run inside **Steam Runtime** containers by Valve
  (sniper/steamrt4, managed by umu):
  https://github.com/ValveSoftware/steam-runtime
* Frame caps and overlay use **MangoHud** by flightlessmango:
  https://github.com/flightlessmango/MangoHud
* RPGMaker MV/MZ render on **NW.js** (Chromium runtime under rpgmaker-linux):
  https://github.com/nwjs/nw.js
