# Hardware and ELF packaging

## Controller reference

The canonical default is the public arcade repository's [JA pin map](https://github.com/USAFA-ECE/ece383-arcade/blob/main/design/README.md#ja-pin-map), with its [Vivado pin fragment](https://github.com/USAFA-ECE/ece383-arcade/blob/main/design/reference/arcade-ja.xdc) and [connector drawing](https://github.com/USAFA-ECE/ece383-arcade/blob/main/design/previews/ja-port.svg). Use the corresponding files in a verified local checkout or fetch them at the recorded arcade-repository commit, preferably the same revision used for ELFintoBIT. No private credentials or local PDF are required. Adapt the XDC fragment's port names to the actual design rather than adding duplicate or unused constraints.

The table below is a convenience snapshot; check it against the selected repository revision. Explicit user wiring overrides take precedence. `~/Downloads/FinalProject.pdf`, section 9, page 5, is an optional supplemental reference if supplied; resolve conflicting references before modifying pins. These FPGA balls apply specifically to **Nexys Video / xc7a200tsbg484-1**. Check another board independently.

| Function | Header | FPGA ball | FPGA direction | Standard |
|---|---|---|---|---|
| P1 Latch | JA1 | AB22 | Output | LVCMOS33 |
| P1 Pulse/Clock | JA2 | AB21 | Output | LVCMOS33 |
| P1 Data | JA3 | AB20 | Input | LVCMOS33 |
| P2 Latch | JA7 | Y21 | Output | LVCMOS33 |
| P2 Pulse/Clock | JA8 | AA21 | Output | LVCMOS33 |
| P2 Data | JA9 | AA20 | Input | LVCMOS33 |

JA4 is reserved for one-wire RGB LEDs. One-player games need not add player 2 ports. Header numbers differ from zero-based array indices. Determine actual port names, not assumed `nes_*` names. Pin assignments alone don't prove NES timing/button-order compatibility.

The public canonical repository [USAFA-ECE/ece383-arcade](https://github.com/USAFA-ECE/ece383-arcade) contains cabinet documentation and `ELFintoBIT.tcl`; `~/Projects/ece383-arcade` is the local checkout when present. The Payton worked example, if still available, is `/home/james/orca/workspaces/383/walleye/paytonnunn/arcade_build`. Its paths, CPU names, memory sizes, and checkpoints are examples, not defaults for another game.

## Tool and build discovery

- Match project/tool versions first. Local 2024.2 tools are under `/tools/Xilinx/Vivado/2024.2` and `/tools/Xilinx/Vitis/2024.2`; binaries may be off PATH. Source settings or use absolute paths. Don't silently upgrade IP.
- Inspect XPR/BD/XDC, IP repo paths, Vitis metadata/linker scripts, and project instructions. Relocate Windows absolute paths as needed. Keep the ELFintoBIT staging path free of spaces: the known helper splits arguments on spaces.
- Pin changes require implementation. Already-correct pins can use verified matching routed artifacts. RTL, CPU, or memory changes require appropriate synthesis/implementation and new handoff export.
- Use separate run/log directories and limited threads/jobs. If waiting is needed, wait on the relevant known busy process, not every idle GUI; never hardcode past process IDs into reusable scripts.
- Report setup, hold, pulse-width, and DRC results honestly. Don't disable checks or add unjustified false paths to manufacture closure.

## Software and memory

Find the game app, not `mb_bootloop*.elf`. Build its platform/BSP and app from the matching XSA. Classic XSCT may support `setws`, `importprojects`, `platform active/generate`, `app switch`, and `app build`; inspect installed help because newer Vitis workflows differ.

The MMI processor `InstPath`, address spaces, and physical BRAM placement must match the BIT. Check ELF entry/reset vector, PT_LOAD physical/virtual addresses, file bytes, BSS, stack, and heap. File size alone cannot establish fit: debug sections don't load, and runtime allocations can exceed file size.

```bash
python3 /home/james/.codex/skills/arcade-package/scripts/verify_elf.py \
  app/Debug/app.elf implemented/design.mmi --processor design_1_i/microblaze_0
```

This helper checks address ranges, not CPU ABI, placement provenance, unbounded stack/heap growth, or runtime correctness. Check those separately. UpdateMEM cannot initialize DDR. Relocate a complete fitting app into local BRAM and rebuild, keeping originals and noting speed implications. If it doesn't fit, don't truncate it or pretend DDR will be initialized from configuration frames.

## ELFintoBIT procedure

Read the helper before use. Its canonical source is [ELFintoBIT.tcl in USAFA-ECE/ece383-arcade](https://github.com/USAFA-ECE/ece383-arcade/blob/main/ELFintoBIT.tcl). Use a verified local copy at `~/Projects/ece383-arcade/ELFintoBIT.tcl`, or fetch it into the game's build directory from the public repository. Do not stop or ask for credentials merely because the local checkout is absent. Download only the helper (and its README if useful); cloning the whole arcade repository is unnecessary.

For reproducibility, resolve the repository's current default-branch commit and fetch `https://raw.githubusercontent.com/USAFA-ECE/ece383-arcade/<commit-sha>/ELFintoBIT.tcl`; record that revision and the downloaded file's SHA-256 with the build. The direct main-branch URL is `https://raw.githubusercontent.com/USAFA-ECE/ece383-arcade/main/ELFintoBIT.tcl`. Check HTTP success and inspect the downloaded Tcl before sourcing it; an HTML error page is not a valid helper. Preserve local modifications rather than overwriting an existing script. If the public source is actually unreachable, report that concrete failure and continue preparing other inputs. Do not silently replace the requested helper with a direct UpdateMEM command.

The known helper uses XSCT metadata and expects:

```text
WORKSPACE/PLATFORM/hw/<hardware>.xsa
WORKSPACE/APP/_ide/bitstream/<BIT name from XSA sysdef.xml>
WORKSPACE/APP/_ide/bitstream/<MMI name from XSA sysdef.xml>
WORKSPACE/APP/Release/APP.elf  OR  WORKSPACE/APP/Debug/APP.elf
```

Release takes precedence over Debug. Ensure the selected one is current; preserve a stale alternative elsewhere if needed. Isolate staging if another session uses the workspace. A new BIT must not use an old-placement MMI. For route-only changes, replacing matching BIT/MMI members inside a copy of the same XSA can be valid; BD/CPU/memory changes require a fresh export.

Run with installed XSCT and `updatemem` on PATH:

```tcl
source /path/to/ELFintoBIT.tcl
set rc [ELFintoBIT -w /path/without/spaces/workspace -a actual_app -o /path/output/C26PaytonNunn_FlappyBird.bit]
if {$rc != 0} {error "ELFintoBIT failed"}
exit
```

Use actual metadata/processor names. Multiple apps must target distinct domains in the same platform; check each ELF's processor mapping. Do not include `-d`/`-l` unless programming was requested. Pure-HDL games need no app ELF: package the verified hardware and explain why embedding is inapplicable.

Verify UpdateMEM logs/status, selected ELF/input hashes, final size/checksum, and pin/timing reports. The end-to-end test, when requested and hardware is available, is standalone startup without a debugger downloading an ELF, followed by controller/gameplay checks.
