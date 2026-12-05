# Arcade game packaging

When asked to package an FPGA game or submit a packaged game to this arcade repository, read and follow [the Arcade Package skill](skills/arcade-package/SKILL.md) in full before starting. This repository-local workflow is shared by Codex and Claude Code; it does not require a separate personal skill installation.

The canonical instructions and supporting resources live under `skills/arcade-package/`. Resolve the skill's relative links and script paths from that directory. Read its hardware, Cloudflare artwork, and pull-request references at the steps that call for them.

The workflow downloads the final project's Vivado/Vitis sources, verifies cabinet IO, builds and embeds the application ELF with `ELFintoBIT.tcl`, uses provided cover art or generates it when a usable method is available, and names game assets `C[class_year][first][last]_[game name]`. Deliver only the packaged `.bit`, optional cover, and modified `bitstreams.csv` to the user's current directory captured at task start, unless they specify another destination. Keep intermediates separate; no build-note file is an output. Preserve other sessions' Vivado processes and report build and physical-testing limitations.

After preparing the package and proposed catalog changes, ask whether the user wants a pull request, as specified in the skill. If submission is already authorized, proceed without asking again. Submit through the contributor's fork and a topic branch, with only the bitstream, optional matching cover, and modified listing CSV. Put provenance and validation evidence in the PR description. Leave the CSV picture field empty when no cover is available. Leave merging and cabinet deployment to maintainers unless separately requested.

Apply this workflow to game packaging and submission tasks, not unrelated repository work. Keep detailed workflow changes in `skills/arcade-package/SKILL.md` and its references so both agent entry points use the same instructions.
