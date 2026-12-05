---
name: arcade-package
description: Download a GitHub FPGA final project and its dependencies, verify arcade controller IO, build Vivado/Vitis artifacts, embed the application ELF with ELFintoBIT.tcl, and deliver a consistently named bitstream, optional provided or generated cover art, and an updated catalog CSV. Use for preparing FPGA games for the arcade cabinet and offering submission through a fork-based pull request.
---

# Arcade Package

Produce only these package outputs: a `.bit` with its application ELF embedded (for processor-based games), an optional matching cover image when provided or generation is available, and the modified `bitstreams.csv`. Keep source files, logs, reports, standalone ELFs, and generation metadata in the build workspace; do not deliver or submit a separate build-note TXT/Markdown file. Report provenance and validation in the conversation and PR description.

## Identify the package

Establish the GitHub repository/ref, final-project paths, target board, cadet's first/last name, graduation class year, game title, and output directory. Infer these from the request and repository when reliable; ask only for missing or conflicting details. The class year is the cadet's graduating class, **not** the build date or a commit year.

Use the stem `C[class_year][first][last]_[game name]`, with a two-digit class year, no spaces, and readable name/title casing. Preserve meaningful capitalization (e.g. `McDonald`, `FPGA`), omit filename punctuation, and don't abbreviate the game title without instruction. Clarify ambiguous identity/transliteration. Example: `C26PaytonNunn_FlappyBird.bit` and `C26PaytonNunn_FlappyBird.png`.

Default delivery is the user's current working directory at the start of the task. Capture that absolute path before changing directories for downloads/builds. Keep sources and intermediates in a separate project-specific build workspace. An explicit filename/destination takes precedence. Do not silently overwrite a different existing package with the same name; identical copies can be reused.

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

## Embed, prepare optional art, and deliver

1. Use `ELFintoBIT.tcl` from the public canonical repository [USAFA-ECE/ece383-arcade](https://github.com/USAFA-ECE/ece383-arcade). Use a verified local copy or fetch the helper directly when absent; no private-repository access is required. Supply the correct workspace, selected app(s), coherent BIT/MMI/XSA, and explicit output path. Guard against stale Release ELFs overriding Debug. Don't pass FPGA-download flags unless programming was requested.
2. Verify tool success, file existence, plausible size, and checksums. Ensure the selected ELF is the one checked for fit. Record revision, processor, hashes, pin map, reports, and limitations. Byte differences alone don't prove bootability.
3. Use a cover supplied by the user, or generate one only when a usable image-generation tool/service is available. Prefer configured Cloudflare Workers AI; read [references/cloudflare.md](references/cloudflare.md) when using it. Another available generator is acceptable; state which method you use. If no cover or working generation method is available, continue without art and leave the CSV picture field empty—do not require API credentials or create a placeholder. For included art, target an 800×600 PNG with the bitstream's exact basename and preserve the subject when resizing. Ground generated art in the game and label it illustrative, not a gameplay screenshot.
4. When art is included, inspect the cover full-size and as a thumbnail: subject, crop, legibility, and spelling if text is present. Keep a useful result; allow at most two deliberate regeneration attempts for visible defects before reporting a limitation. Don't automatically repeat billed POSTs after ambiguous timeouts.
5. Prepare the modified `bitstreams.csv` from the current arcade catalog, preserving its schema and existing entries. Add or update the game row with accurate title/author/class metadata and matching asset basenames; leave `Picture File Name` empty if no art is included. Read [references/pull-request.md](references/pull-request.md) for catalog checks. Deliver the `.bit`, optional cover, and updated CSV to the captured output directory. Preserve unrelated changes in any existing destination CSV and never silently overwrite differing files. Compare checksums, link only these outputs, and state build/physical-test limitations in the response. Successful tools alone are not board testing.

## Offer a pull request to the arcade repository

After the package is built and verified, prepare a reviewable local contribution containing only the named bitstream under `server/bitstreams/`, its optional cover under `server/images/`, and the modified `server/bitstreams.csv`. Keep build evidence in the PR description, not an extra output file. Read [references/pull-request.md](references/pull-request.md) for the fork workflow and catalog checks.

Ask: **“Would you like me to open a pull request to USAFA-ECE/ece383-arcade adding this bitstream, catalog entry, and cover art if available?”** Show the filenames, proposed title/description, and any build or hardware-testing limitations with the question. This is the handoff students and faculty use to submit a packaged game. Wait for an answer before creating a fork, pushing, or opening a PR. If the user already requested a PR or authorized this submission, proceed without asking again. If they decline, keep the completed local package and report its location.

Use the contributor's fork and a topic branch, even if the account has upstream write access. Open the PR against the upstream default branch; never push directly to that branch or merge the PR as part of packaging. Submission does not program the FPGA, deploy to the cabinet, or authorize unrelated repository changes.
