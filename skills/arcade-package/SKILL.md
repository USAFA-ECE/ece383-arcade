---
name: arcade-package
description: Download a GitHub FPGA final project and its dependencies, verify arcade controller IO, build Vivado/Vitis artifacts, embed the application ELF with ELFintoBIT.tcl, and deliver a consistently named bitstream with Cloudflare-generated cover art. Use for preparing FPGA games for the arcade cabinet and offering submission through a fork-based pull request.
---

# Arcade Package

Produce a standalone arcade game package: a `.bit` containing its application when required, a matching cover image, and concise build evidence. Complete download, pin verification, hardware/software build, packaging, art, and delivery within the user's scope.

## Identify the package

Establish the GitHub repository/ref, final-project paths, target board, cadet's first/last name, graduation class year, game title, and output directory. Infer these from the request and repository when reliable; ask only for missing or conflicting details. The class year is the cadet's graduating class, **not** the build date or a commit year.

Use the stem `C[class_year][first][last]_[game name]`, with a two-digit class year, no spaces, and readable name/title casing. Preserve meaningful capitalization (e.g. `McDonald`, `FPGA`), omit filename punctuation, and don't abbreviate the game title without instruction. Clarify ambiguous identity/transliteration. Example: `C26PaytonNunn_FlappyBird.bit` and `C26PaytonNunn_FlappyBird.png`.

Default delivery is `~/Downloads`; keep sources and intermediates in a project-specific workspace. An explicit filename/destination takes precedence. Do not silently overwrite a different existing package with the same name; identical copies can be reused.

## Download the source

- Prefer the available GitHub connector or authenticated `gh`/Git. Resolve and record the commit SHA before downloading; keep components at that revision.
- Inspect the tree/README before choosing paths. Download the integrated Vivado project, Vitis application/platform/BSP, and referenced IP repositories, HDL, constraints, memory initialization files, drivers, XSA, and usable build outputs. A standalone hardware demo may not be the complete game.
- Use shallow sparse checkout when practical. If large Git objects stall it, use authenticated GitHub tree/content/blob APIs for selected paths. Preserve relative paths and verify files against Git blob hashes (or Git checkout integrity); detect LFS pointers, submodules, and missing dependencies.
- Generated simulation waveforms/caches are not needed by default. Inspect sizes before fetching large files; retain anything required for synthesis, implementation, or packaging. Explain exclusions. Never treat partial transfers or LFS pointers as complete source files.
- Reuse GitHub authentication; keep credentials out of URLs/logs. If needed, `~/Projects/secrets/vault.py run -- ...` supplies the vault's `GH_TOKEN` without displaying it.

## Verify hardware/software

Read [references/hardware.md](references/hardware.md) for the cabinet map, tool discovery, memory pitfalls, and embedding procedure.

- Default to the public arcade repository's [JA pin map](https://github.com/USAFA-ECE/ece383-arcade/blob/main/design/README.md#ja-pin-map) and [Vivado pin fragment](https://github.com/USAFA-ECE/ece383-arcade/blob/main/design/reference/arcade-ja.xdc). Fetch these when no local checkout is available; a local PDF is not required. Record the reference revision and verify package pins against the target board's master XDC/schematic. Explicit user wiring overrides take precedence; if a supplied PDF or diagram conflicts, resolve the conflict before remapping.
- Compare active top-level ports, the project constraint set, and implemented IO report. If the mapping matches, document/verify it; do not invent an electrical change. Otherwise modify source XDC and regenerate hardware—never hex-edit pin assignments in a `.bit`.
- Inspect running Vivado processes and memory. Use your own process, logs, output paths, and modest thread count. Never attach to, stop, signal, reset, or overwrite another session's work. Wait if resources, tool availability, or shared project files prevent safe concurrent work.
- Build a real game ELF if missing/stale. A MicroBlaze boot-loop ELF is not the game. Match CPU configuration, endianness, BSP, linker map, and hardware handoff. Preserve game logic and compiler optimization where possible; counter-based gameplay timing can change when moving from DDR to BRAM.
- Check every loadable ELF segment and runtime allocation against the selected processor's MMI. Use `scripts/verify_elf.py` for the range check. Relocating a fitting app to local BRAM is appropriate for standalone boot; don't blindly relocate a larger DDR application. If it will not fit, assess BRAM expansion or a real bootloader and explain substantial scope changes.
- Run timing/DRC and inspect controller IO for changed hardware. Reuse a checkpoint only when it matches the intended hardware and unchanged RTL. Reuse a valid BIT/MMI for software-only packaging; don't rebuild just to rename files. Attempt focused fixes without hiding violations or weakening constraints. Explicitly label remaining limitations.
- Give progress updates about once a minute during builds, transfers, and waits.

## Embed, generate art, and deliver

1. Use `ELFintoBIT.tcl` from the public canonical repository [USAFA-ECE/ece383-arcade](https://github.com/USAFA-ECE/ece383-arcade). Use a verified local copy or fetch the helper directly when absent; no private-repository access is required. Supply the correct workspace, selected app(s), coherent BIT/MMI/XSA, and explicit output path. Guard against stale Release ELFs overriding Debug. Don't pass FPGA-download flags unless programming was requested.
2. Verify tool success, file existence, plausible size, and checksums. Ensure the selected ELF is the one checked for fit. Record revision, processor, hashes, pin map, reports, and limitations. Byte differences alone don't prove bootability.
3. Read [references/cloudflare.md](references/cloudflare.md) and generate art through the **Cloudflare Workers AI API** using `scripts/cloudflare_cover.py`. Ground the prompt in the game, screenshots, palette, and gameplay. Default to an 800×600 PNG with the bitstream's exact basename. Label it as illustrative cover art, not a gameplay screenshot.
4. Inspect the cover full-size and as a thumbnail: subject, crop, legibility, and spelling if text is present. Keep a useful result; allow at most two deliberate regeneration attempts for visible defects before reporting a limitation. Don't automatically repeat billed POSTs after ambiguous timeouts.
5. Copy `.bit` and cover to the delivery directory, compare checksums, and include a short provenance/build note. Link both deliverables and state whether physical boot/controller/gameplay testing occurred. Successful tools alone are not board testing.

## Offer a pull request to the arcade repository

After the package is built and verified, prepare a reviewable local contribution: the named bitstream under `server/bitstreams/`, its matching cover under `server/images/`, the proposed CSV row, and concise build evidence. Read [references/pull-request.md](references/pull-request.md) for the fork workflow and catalog checks.

Ask: **“Would you like me to open a pull request to USAFA-ECE/ece383-arcade adding this bitstream, cover art, and catalog entry?”** Show the filenames, proposed title/description, and any build or hardware-testing limitations with the question. This is the handoff students and faculty use to submit a packaged game. Wait for an answer before creating a fork, pushing, or opening a PR. If the user already requested a PR or authorized this submission, proceed without asking again. If they decline, keep the completed local package and report its location.

Use the contributor's fork and a topic branch, even if the account has upstream write access. Open the PR against the upstream default branch; never push directly to that branch or merge the PR as part of packaging. Submission does not program the FPGA, deploy to the cabinet, or authorize unrelated repository changes.
