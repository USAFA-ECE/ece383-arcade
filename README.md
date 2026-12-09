# ece383-arcade

Applied Reconfigurable Computing And Digital Electronics.

This cabinet uses a Raspberry Pi menu, a Nexys Video FPGA, and an Arduino Due that reads two sets of arcade controls. The Due sends NES controller streams to the FPGA, and sends USB keyboard input to the Pi only while the Pi is on screen. The Pi detects that from its own HDMI connection and signals the Due's D8 through GPIO17 (see [Cabinet Pi setup](#cabinet-pi-setup)).

## Cabinet wiring and physical view

The [wiring guide](design/README.md) includes the Due pin map, JA connector orientation, power rails, LED and HDMI-status level shifters, and bill of materials. The [compatibility review](design/REPOSITORY-COMPATIBILITY.md) records the differences from the existing controller code and the checks still needed on hardware.

![Arcade cabinet physical wiring view](design/previews/04-realistic-breadboard.png)

Open the self-contained Fritzing sketches in Breadboard view:

- [Cabinet interconnect](design/01-arcade-system.fzz)
- [Controls and JA pin wiring](design/02-controls-and-ja.fzz)
- [LED and HDMI interfaces](design/03-led-and-hdmi-interfaces.fzz)
- [Physical wiring view](design/04-realistic-breadboard.fzz)

The physical view uses Fritzing Due artwork and representative Pi 4B artwork; the cabinet's Pi is a Raspberry Pi 3 Model B+. The diagrams still show the HDMI switch's status wire on D8; on the cabinet, D8 is now driven by Pi GPIO17 instead (see [Cabinet Pi setup](#cabinet-pi-setup)). Other components are illustrated. The JA inset and interface assembly are not mechanical or fabrication drawings. See [artwork attribution](design/assets/ATTRIBUTION.md).

### JA connector: front / mating face

![Nexys Video JA connector mating face, pin numbers and arcade assignments](design/previews/ja-port.png)

This redraw follows the supplied cabinet reference: **JA6 is upper left, JA1 upper right, JA12 lower left, and JA7 lower right** when looking into the board socket, with the PCB below it. A view from the wire side is mirrored. The image includes both NES controllers and JA4 for the trackball LEDs. [Full-size SVG](design/previews/ja-port.svg) · [Detailed pin map and pull-ups](design/README.md#ja-pin-map).

## Controller firmware variants

| Firmware | Behavior |
| --- | --- |
| [Existing controller example](controllers/due_interface.c) | Matches the Due in the cabinet (verified for D8 polarity only). Both Start buttons pulse Due D9 to switch HDMI; D8 LOW (from Pi GPIO17) enables Pi HID, HIGH or unconnected blocks it. NES output to the FPGA stays active either way. |
| [Manual-switch Arduino sketch](design/reference/arcade_due_manual_switch/arcade_due_manual_switch.ino) | Silver button switches HDMI directly. D8 reads translated status and enables only Pi HID or FPGA NES output. D9 is unused. |

Use the manual-switch sketch for the wiring shown here. Its project folder can be opened with the Arduino IDE for an Arduino Due with Native USB support. The sketch is a hardware-unverified implementation draft; the legacy example is preserved.

Both use button order **A, B, Select, Start, Up, Down, Left, Right**, on D22-D29 for Player 1 and D30-D37 for Player 2. Every player switch connects to GND and uses an internal pull-up. NES latch/clock/data pins are D2/D3/D4 and D5/D6/D7. The revised wiring adds two 10 kohm data pull-ups to FPGA JA6 3.3 V for open-drain NES output.

> **Pins are remapped in firmware.** The cabinet's controls are not wired in the NES order above, so `C1_PINS`/`C2_PINS` in the manual-switch sketch list the pin of each control *by its physical function*. Measured with the kiosk **Test** tab (2026-12-02): Player 1 Left/Right are swapped (`{22,23,24,25,26,27,29,28}`), and Player 2 has Up/Down/Left/Right and Select/Start in a different order (`{30,31,33,32,36,37,35,34}`). The remap applies to both the Pi keyboard output and the NES output to the FPGA. The wiring tables in `design/` still show the straight D22-D37 order. `tools/test_due_firmware.py` asserts that original order, so it fails until updated.

The manual-switch sketch now sets **`PI_SELECTED_LEVEL` to LOW**: the Pi service drives D8 from GPIO17, and the cabinet measured LOW while the display is on the Pi (with the old HIGH default no keys reached the Pi). If you drive D8 the other way, for example by starting the Pi service with `ARCADE_PI_LEVEL=high`, set it back to HIGH. It releases both destinations during status transitions. Both players can navigate the Pi with arrows, `a`, `b`, Enter and Space; they remain independent NES controllers in FPGA mode.

## Pi software and hardware checks

The kiosk menu (`server/index.html` with its JSON API `server/api.php`) loads bitstreams over the Pi-to-Nexys USB JTAG cable using `openFPGALoader -b nexysVideo`. The older `server/fpgaloader.php` and `server/test.php` pages still work. The Pi uses one GPIO pin, GPIO17, to tell the Due whether the Pi is on screen. The silver HDMI button is independent of both Pi and Due outputs.

`kiosk/index.htm` is a keypress tester; the menu's **Test** tab now covers the same check. The repository contains compiled game bitstreams without their HDL/XDC sources, so their LED, trackball, audio and NES timing compatibility must be checked separately. The trackball remains connected to the FPGA even while Pi video is selected.

## Cabinet Pi setup

The cabinet's Pi (Raspberry Pi 3 Model B+, FullPageOS kiosk, hostname `arcade`) runs this repository from `~/arcade` as the `arcade` user. Connect with `ssh arcade@<address>` from the same network, using the IP address shown on the menu's **System** tab. The name `arcade` usually doesn't resolve on the network, so use the IP. Key-based login is set up for maintainers. For a shortcut, add a `Host arcade` entry with that `HostName` to `~/.ssh/config`, then run `ssh arcade`.

### Install

From the checkout on the Pi, run once:

```sh
./pi/install.sh
```

It installs `git`, `php-cli` and `openFPGALoader`, installs and enables the three services below, and points the kiosk browser at `http://127.0.0.1:8000/`.

| Service | What it does |
| --- | --- |
| `arcade-php` | Serves the kiosk menu from `server/` on `127.0.0.1:8000` (loopback only). |
| `arcade-update` | At boot, runs `tools/arcade-update.sh`: fetches `main` from GitHub and, if it changed, hard-resets the checkout to it. Offline boots keep the current version. The menu's **System → Check for updates** runs the same script. |
| `arcade-hdmi-mode` | Runs `tools/hdmi-mode.sh`, which routes controller keys by setting GPIO17 from the Pi's HDMI state and sets the screen to 1280×720 (below). |

Because `arcade-update` hard-resets the checkout, **commit changes to GitHub rather than editing files on the Pi**; tracked files edited on the Pi are overwritten at the next update. Untracked files are left alone.

### Kiosk menu

The menu has three tabs; **Select** moves between them.

- **Games** lists one folder per class year, oldest first, five cards per row. Press **A** or **Start** to open a folder and again to load a game, and **B** to go back to the class years. While a game is programming, **Cancel** (or **B**) stops it; the FPGA is then left blank or partly programmed until another game is loaded, and the header's "Loaded" label is cleared.
- **Test** checks the USB devices, FPGA and update status, and has a guided button test for both players.
- **System** shows the Pi's address and status, checks for updates, re-detects the FPGA, and reboots or shuts down the Pi.

#### Demos category

**Demos** is always visible beside the class years. **Trackball Color Wheel**
cycles the three/four SK6812 RGB pixels under the trackball together through
red, yellow, green, cyan, blue and magenta, returning to red about every 25.6 s.
It uses JA4/AB18 and the documented 5 V buffer, with brightness capped at 63/255.
After loading, keep the display on the menu: this demo drives the LEDs and has
no HDMI output. Loading another FPGA bitstream replaces the demo.

`server/demos.json` explicitly assigns demo filenames to this category; set
`"output": "leds"` for demos without video, or `"output": "hdmi"` for video demos.
The [HDL, timing reference, testbench and build script](demos/trackball-color-wheel/)
are included. This design has no processor or application ELF.

#### Hidden Consoles category

On the main **Games** screen, where the class-year folders appear, enter
**Up, Up, Down, Down, Left, Right, Left, Right, B, A**. A **Consoles** folder
appears beside the class years for **5 minutes**. Either player's cabinet
controls work; on a keyboard use the arrow keys, `b`, then `a`. No Start press
is required. Held-key repeats do not count as additional presses, and entering
the code inside a folder, dialog, Test, or System does not unlock consoles.

The deadline starts at unlock. Browsing, loading, re-entering the code while
unlocked, and reloading the page do not extend it. At expiry the folder hides;
if it was open, the menu returns to the main category list. A suspended menu
checks the deadline when it becomes active again. Enter the code again on the
main screen for another 5 minutes. A new browser session starts hidden.
Hiding the category does not stop a console already running on the FPGA.
This is a menu visibility feature, not access control for the local PHP API.

Console membership is explicit in `server/consoles.json`: add a console's exact
bitstream basename there as well as its usual four-column CSV entry. Console
entries never fall into **Other** or a class-year folder while hidden. Student
projects such as the fixed-game Game Boy submission retain their class-year
folders unless explicitly listed as consoles.

The SNES package is based on [SNESTang v0.9](https://github.com/nand2mario/snestang/tree/58bb70aba31eb3055aceba910dc1d5c407da853b) (GPL-3.0). Its [corresponding Nexys Video source and rebuild instructions](https://github.com/jamestrimbleafa/ece383-arcade/tree/af1e04d698d4b19b8a89bebb4a6ebdb08dea4807) are pinned to the packaged build. It includes its menu firmware and an original hardware diagnostic.
Put user-supplied `.sfc`/`.smc` ROMs in an SD card's `SNES` folder and select them
from its menu. Standard cartridges up to 8 MiB are supported; enhancement chips
such as Super FX and SA-1 are disabled, so Yoshi's Island is not supported.
No commercial ROMs are included. The cover is a capture from a user-supplied
Super Mario World ROM running on the Nexys Video. Onboard D-pad buttons work;
Center is A/B/Start/Select for SW2:SW1 = 00/01/10/11. At `10`, briefly press
Center+Up to open the ROM menu, then use `00` and Center to select.
For both consoles, **SW0 off selects analog stereo line-out (green jack);
SW0 on selects HDMI audio**. The unselected output is silent, and switching
does not reset the console.

The NES package is based on [NEStang v0.12](https://github.com/nand2mario/nestang/tree/869140ca36953e6f0395de357a86c90823f84585) (GPL-3.0), reusing the SNES port's Nexys Video board interfaces. Its [corresponding source and rebuild instructions](https://github.com/jamestrimbleafa/ece383-arcade/tree/5be681a7f94287327f4178d8d1ceb6b051d995fd) include the embedded menu firmware and original NES diagnostic. Put user-supplied `.nes` files in the SD card's `NES` folder. Press Select+Start to open the menu; onboard controls match SNES above. The loader accepts PRG up to 2 MiB and CHR up to 1 MiB. FDS and persistent saves are not supported; broad mapper compatibility and audio fidelity remain unverified. No commercial ROM is included.

Run the unlock/deadline regression tests with `node --test tools/test_console_access.cjs`.

The menu uses a retro pixel style with two bundled open-license fonts (`server/fonts/`), so it needs no internet connection. It is tuned for the Pi 3B+ at the cabinet's 1280×720 screen mode: pictures are scaled once in the browser to their on-screen size, and the style avoids blur, gradients and transparency on content. JPEG and PNG covers both work; art at 800×600 (4:3) fits the cards best. The menu reloads itself within about 15 seconds when the checkout's version changes.

#### Which class-year folder a game goes in

Except for explicit entries in `server/consoles.json`, the folder comes only from the **bitstream's file name**. The CSV title, description and picture don't affect it.

- The name must **start** with `C` or `c` followed by **exactly two digits**, the class year. `C25` means Class of 2025.
- Anything can follow the two digits. The standard name is `C[class year][First][Last]_[Game].bit`, the format the packaging skill produces.
- A name that doesn't match goes in the **Other** folder, at the end of the list.
- Inside a folder, games are sorted by their CSV title.

| Bitstream file name | Folder |
| --- | --- |
| `C25SamCook_Breakout.bit` | Class of 2025 |
| `c25samcook_breakout.bit` | Class of 2025 |
| `C26_Tetris.bit`, `C26-Tetris.bit` | Class of 2026 |
| `C250Game.bit` (three digits) | Other |
| `C2Game.bit` (one digit) | Other |
| `Mario.bit`, `Breakout_C25.bit` (year not at the start) | Other |

Use the cadet's **graduating class year**, not the year the game was built. To move a game to a different folder, rename its `.bit` file and update its `Bitstream File Name` in `server/bitstreams.csv` to match. A new class year gets its own folder automatically, with no code change.

### Routing controller keys (GPIO17 → Due D8)

The cabinet's HDMI switch reports only the selected source as connected, so the Pi's own HDMI status (`/sys/class/drm/card0-HDMI-A-1/status`) shows whether the Pi is on screen. `tools/hdmi-mode.sh` checks it ten times a second:

| Screen | Pi HDMI status | GPIO17 / Due D8 | Pi gets keys |
| --- | --- | --- | --- |
| Pi | `connected`, held for 0.25 s | LOW | Yes |
| Pi, first 0.25 s after switching | `connected` | HIGH | No |
| FPGA | `disconnected` | HIGH | No |

The 0.25-second guard stops a button pressed just as the switch or monitor changes input from starting something on the Pi menu. A disconnect during the guard keeps keys blocked. The FPGA always receives the NES controller streams.

Wiring: Pi **GPIO17 (header pin 11)** → 5 kΩ resistor → Due **D8**, with the Pi and Due sharing ground. Header pin 17 is 3.3 V power, not GPIO17. Disconnect the HDMI switch's status wire from D8. Both boards use 3.3 V logic, so no level shifter is needed.

Settings (environment variables in `pi/arcade-hdmi-mode.service`): `ARCADE_PI_GUARD_MS` (guard in milliseconds, default `250`), `ARCADE_HDMI_POLL` (seconds between checks, default `0.1`), `ARCADE_PI_LEVEL` (`low` by default, matching `controllers/due_interface.c`; `high` inverts), `ARCADE_MODE_GPIO` (default `17`), and `ARCADE_DISPLAY_MODE`.

**Screen resolution.** The cabinet runs its screen at **1280×720**, which the Pi 3B+ draws much faster than 1920×1080. The same service sets this with `xrandr` each time the Pi's screen connects, retrying until the kiosk display is up, because `ARCADE_DISPLAY_MODE=1280x720` is set in its service file. Remove that variable to go back to the screen's default resolution. The `video=HDMI-A-1:1280x720@60` option on the kernel command line (`/boot/firmware/cmdline.txt`) only affects the boot console; the kiosk's X display ignores it.

`arcade-update` refreshes the checkout but does not reinstall service files. After changing anything in `pi/*.service`, run `./pi/install.sh` (or copy the file to `/etc/systemd/system/`, then `sudo systemctl daemon-reload` and restart the service). To watch it work, run `journalctl -u arcade-hdmi-mode -f` on the Pi.

## Run the PHP web server manually

On the cabinet, `pi/install.sh` sets this up as a service; this section is for running it by hand, for example on a development Pi. The Pi must execute PHP to serve the loader. Run these commands in a terminal on the Pi, using a local checkout of this repository. On Raspberry Pi OS / Debian, install PHP CLI and openFPGALoader:

```sh
sudo apt update
sudo apt install php-cli openfpgaloader
cd ~/ece383-arcade
php -v
openFPGALoader --list-boards
```

Confirm that `nexysVideo` appears in the board list. Connect a USB data cable from the Pi to the Nexys Video **PROG / USB-JTAG** port and power the FPGA board from its normal supply. This is separate from the trackball's USB HOST connection. The same user who starts PHP needs access to the USB programmer. If access is denied, install/check the openFPGALoader udev rules and their `plugdev` or `dialout` group membership, then log out/in and reconnect the cable; see the [official installation guide](https://trabucayre.github.io/openFPGALoader/guide/install.html#udev-rules).

From the repository root, start the web server:

```sh
PHP_CLI_SERVER_WORKERS=4 php -S 127.0.0.1:8000 -t server
```

`PHP_CLI_SERVER_WORKERS=4` lets the server answer several requests at once, as the `arcade-php` service does. With a single worker, **Cancel** waits behind the load it is trying to stop and has no effect.

Leave that terminal running. Open **http://127.0.0.1:8000/** in the Pi's browser for the kiosk menu, or **http://127.0.0.1:8000/test.php** for the older link list. On `test.php`, each game link requests `fpgaloader.php?name=FILENAME.bit`, and the loader runs `openFPGALoader -b nexysVideo` for that file. With this document root, the URL is `/fpgaloader.php`, without a `/server/` prefix. Stop the server with Ctrl+C. PHP's [`-S` and `-t` options](https://www.php.net/manual/en/features.commandline.webserver.php) provide this local web server and select its document root.

For a direct load of an existing game, visit:

```text
http://127.0.0.1:8000/fpgaloader.php?name=C25Dutt_FinalProject_Mario.bit
```

That URL immediately reprograms the FPGA. The loader resolves filenames relative to **`server/bitstreams/`**. New games need a `.bit` file there and a row in `server/bitstreams.csv`; the column order is `Title,Bitstream File Name,Picture File Name,Description`. Put optional pictures in `server/images/`. Start the file name with the class year, such as `C27AndersEnga_RaycastingEngine.bit`, so the menu files it in the right class-year folder (see [the folder rules](#which-class-year-folder-a-game-goes-in)). Use simple filenames such as `my_game.bit` with letters, numbers, underscores and periods, because the current loader constructs a shell command from the name.

The page shows the programmer's output. If loading fails, run the same command as the PHP user to see the underlying error:

```sh
openFPGALoader -b nexysVideo server/bitstreams/C25Dutt_FinalProject_Mario.bit
```

If PHP reports `shell_exec` is disabled or undefined, check `php --ini` and the CLI configuration's `disable_functions`; the loader requires `shell_exec` and `openFPGALoader` in PHP's inherited `PATH`. The command loads volatile FPGA configuration memory; it must be repeated after power loss. See [openFPGALoader first steps](https://trabucayre.github.io/openFPGALoader/guide/first-steps.html#programming-a-development-board).

The loopback binding is for the browser running on the Pi. Keep this unauthenticated FPGA-programming endpoint local to the cabinet; PHP's built-in server is intended for development and controlled demonstrations. It must be running before the kiosk browser opens the menu. This command starts it manually; `pi/install.sh` installs it as the `arcade-php` boot service.

## Package a game with the AI skill

Repository-root [AGENTS.md](AGENTS.md) and [CLAUDE.md](CLAUDE.md) direct Codex and Claude Code to the same packaging skill. Open this checkout in either agent and ask it to package a game; a separate personal skill installation is optional. The detailed workflow is maintained once in `skills/arcade-package/SKILL.md`.

The [Arcade Package skill](skills/arcade-package/SKILL.md) guides an AI coding agent through downloading a GitHub final project, checking cabinet IO, building the game, embedding its Vitis ELF, and preparing optional cover art from a provided image or an available generation service. Run it on a **Vivado/Vitis development workstation** with a local checkout of this repository.

Open the checkout in your coding agent and give it this prompt; replace the repository URL and identity with the cadet's name and game's details:

```text
Read skills/arcade-package/SKILL.md and use it to package the final project
from https://github.com/OWNER/REPOSITORY.git.
The author is C26 Samuel Quick and the game is Space Invaders.
Check the controller pins against this arcade repo, embed the application
ELF with ELFintoBIT.tcl, and include cover art if I provide it or generation
is available. Deliver the outputs to my current directory. Keep existing Vivado sessions
running and give me progress updates about once a minute.
```

If the skill is already installed in Codex and appears in its available skills, invoke it directly:

```text
Use $arcade-package to package https://github.com/OWNER/REPOSITORY.git
for C26 Samuel Quick, Space Invaders.
```

Provide a branch/commit or final-project subfolder if the repository has several candidates. The agent can infer the author, graduating class, and title from project documentation when those are clear; the class year is **not the build year**.

Before starting, make these available to the agent:

- Git/GitHub access to the source repository, including authentication for private projects.
- Compatible Vivado and Vitis/XSCT tools, the MicroBlaze toolchain when needed, and the project's source/IP dependencies. The skill checks for missing or stale build artifacts.
- Optional Cloudflare artwork generation: Python 3 with Pillow, a Cloudflare Workers AI token in `CLOUDFLARE_API_TOKEN`, and the intended `CLOUDFLARE_ACCOUNT_ID` (or an unambiguous account the token can discover). Supply credentials through the environment or a vault, never in a prompt or committed file. See the [Cloudflare setup and helper](skills/arcade-package/references/cloudflare.md). A provided cover or another available generator also works; if neither is available, packaging proceeds without artwork.

The default output directory is the user's **current directory when the task starts**, unless another destination is specified. The only package outputs are `C[class_year][first][last]_[game name].bit` with the application ELF embedded, an optional matching **800×600 PNG** cover, and the modified `bitstreams.csv`. Sources, build logs, and generation metadata stay in the build workspace; no build-note TXT file is delivered or submitted. For the example above, the stem is `C26SamuelQuick_SpaceInvaders`. The skill uses this repository's [JA pin map](design/README.md#ja-pin-map), [XDC fragment](design/reference/arcade-ja.xdc), and [ELFintoBIT.tcl](ELFintoBIT.tcl); a separate pinout PDF is unnecessary.

Review the agent's response and PR description for source revisions, software repairs, memory fit, timing/DRC results, and any remaining limitations. Before cabinet deployment, test a cold start, controller inputs, and gameplay on the board.

After preparing the package, the skill asks whether you want to submit it to this repository. It shows the proposed filenames, catalog metadata, and testing limitations before asking. Say yes to have the agent push a topic branch to **your fork** and open a pull request against `USAFA-ECE/ece383-arcade`; upstream write access is unnecessary. If you request a PR in the original prompt, the agent proceeds without asking again.

To request packaging and submission together, add:

```text
When the package is ready, submit it through my fork as a pull request to
USAFA-ECE/ece383-arcade. Include only the bitstream, optional cover, and modified bitstreams.csv.
Put provenance and validation details in the PR description.
```

The contribution places the bitstream in `server/bitstreams/`, any available cover in `server/images/`, and one row in `server/bitstreams.csv` using `Title,Bitstream File Name,Picture File Name,Description`. Leave the picture field empty when no cover is available. See the skill's [pull-request workflow](skills/arcade-package/references/pull-request.md) for validation and review details. Maintainers review and merge the PR. The cabinet picks up merged games at its next boot, or right away from the menu's **System → Check for updates**.

## Manually package an ELF inside a bitstream

For a MicroBlaze game, embed the compiled program into the FPGA's block RAM initialization so the PHP loader only needs the resulting `.bit`. Do this on the **Vivado/Vitis development workstation**, then copy the packaged bitstream to the Pi. The Pi does not need Vivado or Vitis to load it.

You need the hardware design's **matching implemented `.bit` and `.mmi`**, plus an **ELF built for that design's processor and memory map**. The program sections being embedded must fit the mapped block RAM. An application linked into external DDR needs a separate boot/loading strategy; this step does not embed a DDR image into BRAM. These source/build inputs are not included with this repository's existing compiled game bitstreams.

### Use the included ELFintoBIT Tcl helper (classic Vitis / XSCT)

1. Generate the hardware bitstream in Vivado and export its hardware platform **including the bitstream**. Build the corresponding Vitis platform and application. The helper expects the platform XSA under `WORKSPACE/PLATFORM/hw/`, the imported `.bit` and `.mmi` under `WORKSPACE/APP/_ide/bitstream/`, and `APP/Release/APP.elf` or `APP/Debug/APP.elf`.
2. In classic Vitis, open **Vitis → XSCT Console**. Source the repository's script, then select the workspace and application. Replace the example absolute paths and `my_game` application name; keep paths free of spaces because this helper splits arguments on spaces. Use forward slashes on Windows as well.

```tcl
source /home/you/ece383-arcade/ELFintoBIT.tcl
ELFintoBIT -w /home/you/vitis-workspace -a my_game -o /home/you/my_game_with_elf.bit
```

3. Check that the console reports successful `updatemem` execution and lists the output file. Without `-o`, the default output is `WORKSPACE/APP/_ide/bitstream/download.bit`. **Release takes precedence over Debug** if both ELFs exist; ensure the selected build is current. Rebuild/repackage after changing the software.
4. Optionally add `-d` to generate and download to an attached FPGA, or use `ELFintoBIT -l` to download the last generated result. These options need a board connected to the development workstation; they are unnecessary when copying the result to the Pi.

The helper invokes `updatemem` and the shell tools `unzip`, `grep`, `cp`, and `rm`; make those available in its environment. For a terminal XSCT session, source your installed Vitis `settings64.sh`, run `xsct`, then use the same Tcl commands. The included [ELFintoBIT guide](ELFintoBIT_README.html) has more options. Its Unified IDE section describes Python/wrapper files that are **not included in this repository**; use the direct method below if those files or XSCT workspace support are unavailable.

### Use UpdateMEM directly

Source your installed Vivado `settings64.sh` to put `updatemem` on `PATH`. From your hardware/software build directory, replace these example filenames and the processor instance path:

```sh
mkdir -p packaged
updatemem -force \
  -meminfo build/design_1_wrapper.mmi \
  -bit build/design_1_wrapper.bit \
  -data software/Debug/my_game.elf \
  -proc design_1_i/microblaze_0 \
  -out packaged/my_game_with_elf
```

This produces `packaged/my_game_with_elf.bit`. Set `-proc` to the exact `Processor` element's `InstPath` in your `.mmi`; `design_1_i/microblaze_0` is an example. Use the `.mmi` from the same hardware build as the unencrypted input `.bit`. UpdateMEM maps ELF contents into the described block RAM; no new hardware implementation is needed for a software-only update that still fits that memory map. See AMD's [UpdateMEM overview](https://docs.amd.com/r/2023.1-English/ug1580-updatemem/Introduction) and [command arguments](https://docs.amd.com/r/en-US/ug1580-updatemem/Arguments-for-updatemem).

Copy the resulting `.bit` into the Pi checkout's `server/bitstreams/`, add its CSV entry, and load it through the PHP menu. Verify that the program starts after programming **without a Vitis debugger downloading a separate ELF**; that is the end-to-end check that the packaged image contains the program and boots correctly.

## Rebuild and validation

Python 3 and a C++11-capable `g++` are needed for the checks. Inkscape is only needed to render a PNG preview.

```sh
python3 tools/build_realistic.py
python3 tools/build_ja_port.py
python3 tools/validate_design.py
python3 tools/test_due_firmware.py
inkscape design/previews/04-realistic-breadboard.svg --export-type=png --export-filename=design/previews/04-realistic-breadboard.png --export-width=2800
inkscape design/previews/ja-port.svg --export-type=png --export-filename=design/previews/ja-port.png --export-width=1800
```

The builders regenerate all four native sketches, SVG previews, endpoint metadata and custom parts. Generated raw `.fz` files and `design/parts/` are ignored because the `.fzz` sketches embed their parts.

The validator checks archive/SVG integrity, reciprocal connector links, upstream pin compatibility, supply separation and manual-switch routing. Firmware tests run against mocked Arduino and Keyboard APIs; they do not establish SAM3X interrupt timing or compile for the actual Due board. Native Fritzing application opening/export and hardware behavior remain unverified.
