---
name: cyl-ci-dry-run
description: "Use when a task touches CI/CD of CYLWebViewController: a workflow, scripts/ci-*.sh, the release or mirror script (scripts/sync-spm-mirror.sh), a dry run of the local CI, or reading CI results to decide a merge. Reads the ci-cd tag file in full first, runs the workflows' own steps locally, uses simslim (mobai) for simulator work and screenshots, dry-runs the release script against a local bare repository."
---

# CI/CD and the dry run of local CI

Full rule: [docs/instructions/ci-cd.md](../../../docs/instructions/ci-cd.md) (tag: `ci-cd`). Status: [docs/CI.md](../../../docs/CI.md).

## Steps

1. Read the tag file and docs/CI.md in full, every line, before any CI/CD operation. For an example, also read
   [docs/instructions/examples.md](../../../docs/instructions/examples.md) in full first.
2. Run the Linux-type steps of `cross-platform.yml` and `ios.yml` as written (sync check, bundle check, `node --test` lines,
   shellcheck, `scripts/tests/ci-docs-only-test.sh`). No `act`, no Docker.
3. iOS jobs on the Mac from an APFS copy under `/tmp/xpr` (rsync `--exclude='._*' --exclude=.git`), new derived data, your own
   simulator: `xcrun simctl create`, then `simslim on <udid>` and `simslim status <udid>`. Install with
   `brew install mobai-app/tap/simslim` when `which simslim` is empty.
4. Screenshot: `xcrun simctl io <udid> screenshot <file>`; look at it before reporting. Delete only your own simulator.
5. Release script: `CYL_SPM_MIRROR_URL=<local bare repo> CYL_SPM_MIRROR_TAG=<x.y.z> CYL_SPM_SOURCE_SHA=<commit> bash scripts/sync-spm-mirror.sh master`
   twice; the second run writes nothing. Never the real mirror without the owner's word.
6. Report what ran, what did not, and why. Other platforms run on the Windows machine.
