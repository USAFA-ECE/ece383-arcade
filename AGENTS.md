# Arcade game packaging

When asked to package an FPGA game or submit a packaged game to this arcade repository, read and follow [the Arcade Package skill](skills/arcade-package/SKILL.md) in full before starting. This repository-local workflow is shared by Codex and Claude Code; it does not require a separate personal skill installation.

The canonical instructions and supporting resources live under `skills/arcade-package/`. Resolve the skill's relative links and script paths from that directory. Read its hardware, Cloudflare artwork, and pull-request references at the steps that call for them.

The workflow downloads the final project's Vivado/Vitis sources, verifies cabinet IO, builds and embeds the application ELF with `ELFintoBIT.tcl`, uses provided cover art or generates it when a usable method is available, and names game assets `C[class_year][first][last]_[game name]`. Deliver only the packaged `.bit`, optional cover, and modified `bitstreams.csv` to the user's current directory captured at task start, unless they specify another destination. Keep intermediates separate; no build-note file is an output. Preserve other sessions' Vivado processes and report build and physical-testing limitations.

After preparing the package and proposed catalog changes, ask whether the user wants a pull request, as specified in the skill. If submission is already authorized, proceed without asking again. Submit through the contributor's fork and a topic branch, with only the bitstream, optional matching cover, and modified listing CSV. Put provenance and validation evidence in the PR description. Leave the CSV picture field empty when no cover is available. Leave merging and cabinet deployment to maintainers unless separately requested.

Apply this workflow to game packaging and submission tasks, not unrelated repository work. Keep detailed workflow changes in `skills/arcade-package/SKILL.md` and its references so both agent entry points use the same instructions.

# Working on the cabinet (Pi, kiosk menu, Due firmware)

Hardware: Raspberry Pi 3B+ (FullPageOS kiosk, 1280×720) runs the menu and programs a Nexys Video FPGA over USB-JTAG; an Arduino Due reads both players' controls and sends them as USB keyboard keys to the Pi or as NES streams to the FPGA. See `README.md` for wiring and `design/` for the Fritzing files. Do not put passwords or other credentials in this repository.

## How the Pi runs this repo

- The Pi's checkout is `~/arcade`. `arcade-update` (`tools/arcade-update.sh`) hard-resets it to `origin/main` at every boot and from the menu's **System → Check for updates**. **Commit and push changes; never hand-edit tracked files on the Pi.** Untracked files survive, but a later upstream file at the same path overwrites them silently.
- `arcade-php` serves `server/` on `127.0.0.1:8000` (menu `server/index.html`, JSON API `server/api.php`); `arcade-hdmi-mode` drives GPIO17 → Due D8 from the HDMI state. Unit files are in `pi/`; `pi/install.sh` provisions a fresh Pi.
- Reach the Pi by SSH at the IP shown on the menu's **System** tab (the hostname doesn't resolve). The laptop must be on the Pi's subnet; it silently loses the route when Wi-Fi switches networks. Don't use `pkill -f <pattern>` over SSH (it kills your own shell), and keep work on the Pi light (compile elsewhere): it has browned out and dropped off the network before.

## Menu (`server/index.html`)

- Single file, pixel/terminal style, built for **1280×720**. Every tab must fit that screen without scrolling (Test tab included, even with long failure messages) and be fully operable with the controller keys: arrows move, A/Enter selects, B goes back, Select/Space changes tab.
- To check layout, screenshot at 1280×720 with headless Chrome against a local static server proxying `api.php` to the Pi (SSH tunnel to its loopback port; the API only accepts a `localhost`/`127.0.0.1` Host).
- `node --test tools/test_console_access.cjs` covers the console-unlock logic.

## Due firmware (`design/reference/arcade_due_manual_switch/`)

- `C1_PINS`/`C2_PINS` are listed **by physical function** because the cabinet isn't wired in the straight NES order (measured with the Test tab); the remap applies to both the keyboard and the FPGA NES output. `PI_SELECTED_LEVEL` is **LOW** to match `tools/hdmi-mode.sh`; with HIGH no keys reach the Pi.
- Verify logic with `python3 tools/test_due_firmware.py` (host mocks only; it rewrites `design/firmware-validation.txt`) and `python3 tools/validate_design.py`.
- Build on a laptop, not the Pi: `arduino-cli` with core `arduino:sam` and library `Keyboard`, FQBN `arduino:sam:arduino_due_x` (native USB port). Flash from the Pi, where the Due is attached: copy the `.bin`, `stty -F /dev/ttyACM0 1200`, wait 2 s, then `bossac --port=ttyACM0 -U true -i -e -w -v -b file.bin -R` (bossac ships with the `arduino:sam` core). The Due re-enumerates as a keyboard (`2341:003e`) afterwards. If no keys arrive, capture raw events from `/dev/input/event*` on the Pi before changing code.

## Pi Games (emulation)

- The **Pi Games** tab runs open-source and user ROMs with Mednafen (NES, Game Boy, GBA, PC Engine) on the Pi itself. `server/emulators.json` lists systems and bundled games (licenses in `server/roms/LICENSES.md`); any ROM in `~/roms/<system>/` is listed automatically. No commercial ROMs are bundled.
- `tools/arcade-setup.sh` installs everything (mednafen, openFPGALoader, ROM folders); `arcade-update.sh` runs it after each update check as a low-priority transient unit, and `pi/install.sh` calls it. No extra daemon.
- Key mappings live in `emulation/mednafen.settings` and are passed on every launch (arrows, `a`, `b`, Space = Select, Enter = Start). Both players are OR'd by the Due, so emulated games are effectively one-player.
- `tools/emu-launch.sh` freezes Chromium (SIGSTOP), runs the game, and thaws it afterwards. `tools/emu-exit-watch.py` quits the game when Select + Start are held for 1 s.
- **Rust games** (the RUST folder in Pi Games) are native binaries built on a laptop, committed under `server/rust/<id>/` as `{<id>, game.json, cover.png}` (`game.json`: `title`, `desc`, `bin`, `image`), and listed automatically after the Pi pulls them. Build for the Pi's 32-bit ARM with `cargo build --release --target armv7-unknown-linux-musleabihf` (static, no libraries needed; `rust-lld` as linker). Games open a borderless fullscreen X11 window and read the cabinet keys (arrows, `a`, `b`, Space, Enter); `tools/emu-launch.sh` runs any ELF binary directly instead of Mednafen. Commit only the binary, `game.json` and cover, never build output.
