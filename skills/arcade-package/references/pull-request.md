# Submit a packaged game

Use this workflow after local packaging, when preparing the optional submission offer or carrying out an already authorized PR request. The target is `USAFA-ECE/ece383-arcade`; students and faculty contribute through their own forks.

## Prepare the contribution

- Inspect the current upstream default branch, repository instructions, contribution/PR templates, catalog, and asset conventions. Use an isolated checkout or clean topic branch based on that upstream revision. Do not carry unrelated local history or replace newer catalog entries with an older local copy.
- Copy the verified `.bit` to `server/bitstreams/` and, when available, its matching cover PNG to `server/images/`. Reuse the reviewed provided/generated cover from packaging; a PR does not require another paid generation. Compare hashes with the delivered package. Detect unresolved LFS pointers and follow the repository's existing asset policy.
- Preserve the CSV schema and existing rows. Add one row with `Title,Bitstream File Name,Picture File Name,Description`, using a CSV writer for quoting. Use basenames, not paths. Include the readable game title and an accurate description identifying the author and graduating class. Do not add columns without updating the consumer. When no art is included, keep `Picture File Name` empty while retaining all four columns. Put detailed provenance in the PR description, not an extra file or CSV column.
- Check for an existing title/bitstream entry and existing destination files. Reuse identical assets; resolve differing files or an intended update rather than silently overwriting or duplicating a game. The game submission contains only the packaged `.bit`, optional cover, and modified listing CSV. Exclude build-note files, standalone ELFs, reports, generation sidecars, tool caches, credentials, private local paths, and unrelated projects.
- Record the source repository/ref, author/class, board, tools, pin map, ELF memory fit, software repairs, artifact hashes, timing/DRC findings, and physical-test status in the PR description. Clearly distinguish generated cover art from a screenshot. Report remaining failures honestly; do not call an untested or timing-failing package hardware validated.

Prepare these local files and show the proposed contribution before the submission question in `SKILL.md`. Prior explicit authorization to submit covers the following steps; do not ask twice.

## Fork, push, and open the PR

1. Discover the authenticated contributor and upstream default branch. Reuse an existing fork whose parent is the target repository; otherwise create a fork under the contributor's account once submission is authorized. Use existing authentication without exposing tokens. A local vault wrapper is optional and environment-specific.
2. Commit the scoped changes on a topic branch and push **only that branch to the contributor's fork**. Do not push upstream, force-push shared branches, or copy unrelated branch history. Keep the upstream base and fork head explicit.
3. Open a PR from `CONTRIBUTOR:TOPIC_BRANCH` to the upstream default branch. Use the repository's PR template when present. Lead with the game and resulting catalog entry, then describe validation and limitations. Include a cover preview when practical. If tooling needs a multiline body file, write its exact text to a temporary file and pass that file rather than interpolating shell text.
4. Verify the PR's base repository/branch, fork head, file list, and status. Check for an existing PR on the branch before retrying creation after an ambiguous error. Return its URL and summarize any remaining checks. Leave review and merging to maintainers.

## Validation before submission

Parse the CSV and check the new row has four fields, unique filenames, an existing bitstream, and artifact hashes matching the verified package. If the picture field is nonempty, check the referenced image exists, has the matching basename, and has the expected dimensions; an empty picture field is valid. Run relevant repository catalog tests if present; otherwise render the current menu locally to confirm it recognizes the new row without invoking the FPGA loader. Check the diff for unrelated changes and run `git diff --check`. Rebuilding hardware is unnecessary when submitting unchanged verified outputs. A menu check or successful build is not a physical boot/controller/gameplay test.
