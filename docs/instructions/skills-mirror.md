# iOS: skills in the Swift mirror and the Claude plugin (tag: `skills-mirror`)

Moved verbatim on 2026-12-27 from [docs/learn-codebase/README.md](../learn-codebase/README.md) (200-line limit: see
[instructions.md](instructions.md)). Section numbers are those of that guide; a section not found here is in the guide.

## 9. Sync the skills to the mirror repository

The skills integrators use are read from the **mirror repository**, not from the source repository. The mirror is named after the project plus `-Swift`: for `CYLWebViewController` it is `ChenYilong/CYLWebViewController-Swift`.

- **Open owner item (2026-12-16):** that repository did **not exist** when this guide was written (`gh repo view` could not resolve it), and the source repository has no secret for it. The first sync needs it created (public, default branch `master`) and a fine-grained token with contents: write on the mirror only. Until then the sync script has only been run against a local bare repository.
- **Where the skills are:** edited in the source repository (`docs/instructions/skills/`, `docs/instructions/integrator-skills/`); published at `https://github.com/ChenYilong/CYLWebViewController-Swift/tree/<branch>` in the mirror. Every link or instruction written for integrators points at the mirror, never at the source repository.
- **How they get there:** `scripts/sync-spm-mirror.sh <branch>` copies `Package.swift`, `Sources/`, `Tests/`, `LICENSE`, `docs/instructions/skills/` (as `.agents/skills/`), `docs/instructions/integrator-skills/` (as `docs/skills/`) and `.claude-plugin/` (with the skill paths in `plugin.json` rewritten to `docs/skills/`) of a pushed branch into the mirror. It **replaces everything** in the mirror except `.git`, so never edit the mirror by hand and never copy files into it: the next sync deletes them. No workflow runs it yet: it is run by hand (or by a release workflow once the owner adds one, with the token as a secret).
- **After a `learn-codebase` run:**
  1. Open the pull request with the skill edits and the refreshed mirror README and get it merged into `master` (the script only syncs a branch that is already pushed to `origin`).
  2. Run `scripts/sync-spm-mirror.sh master` from the repository root, with `CYL_SPM_MIRROR_TOKEN` set in the environment (never printed). It never forces a push. Add `CYL_SPM_MIRROR_TAG=<x.y.z>` for a release.
  3. Verify: `gh api repos/ChenYilong/CYLWebViewController-Swift/contents/.agents/skills --jq '.[].name'` lists the skills, and the latest mirror commit message names the source commit (`Sync from ChenYilong/CYLWebViewController@<sha> (<branch>)`).
  4. Add the mirror commit to the run's `CHANGES.md` entry.
- **Update the mirror's README in the same run.** The mirror's `README.md` is generated at every sync from `scripts/spm-mirror-README.md` in the source repository (`@SHA@` and `@BRANCH@` are filled in); never edit the mirror's README directly. After the skills are updated, refresh its "Integrate with the agent skills" section from the verified skills, with four rules:
  1. The skill table lists exactly the skills in `.claude-plugin/plugin.json`, each with the task it answers and one example request taken from its current `SKILL.md`.
  2. The install commands, the `#<tag>` pin, the update commands, the minimum iOS version and the Swift tools version match `Package.swift` as read in this run.
  3. Nothing in it is a lead from the notes: every statement is checked in the code or the skill.
  4. It goes in the same pull request as the skill edits; after the sync, open the mirror's front page and check that the section renders and the commands match section 10.
- **Pushing to the mirror is outside the repository and cannot be undone cleanly.** Do it only after the pull request is merged and the owner asked; if the token is missing, stop and tell the owner instead of looking for another way.

## 10. Use the skills with `claude plugin` (for integrators)

The repository is also a Claude Code plugin marketplace: `.claude-plugin/marketplace.json` lists one plugin, `cylwebviewcontroller-skills`, whose `plugin.json` lists the **integrator** skills one by one in `skills` (today: `cyl-integrate-webview`, at `./docs/instructions/integrator-skills/cyl-integrate-webview`; `./docs/skills/cyl-integrate-webview` in the mirror). The maintainer skills in `.agents/skills/` reach the mirror but are not loaded into an integrator's session. **A new skill is not exposed automatically:** when a run adds an integrator skill, add its path to `.claude-plugin/plugin.json` in the same pull request, and its row to the mirror README table.

```sh
# add the marketplace once (user scope by default; --scope project writes it into the project's settings)
claude plugin marketplace add ChenYilong/CYLWebViewController-Swift#<tag>

# install the skills
claude plugin install cylwebviewcontroller-skills@cylwebviewcontroller

# check, update, remove
claude plugin list
claude plugin marketplace update cylwebviewcontroller
claude plugin update cylwebviewcontroller-skills@cylwebviewcontroller
claude plugin uninstall cylwebviewcontroller-skills@cylwebviewcontroller
```

In Claude Code the skill appears as `/cylwebviewcontroller-skills:cyl-integrate-webview`. Restart the session after installing. Without the plugin, copy `docs/skills/` (and, if you want the maintainer rules, `.agents/skills/`) from the same tag of the mirror into your project; other agents that read `.agents/skills` use that folder as it is.

- **Match the release you integrate:** each release tag of the mirror carries the skills of that release; update the plugin after every upgrade of the library.
- **Verified 2026-12-16:** `claude plugin validate .` on the repository and on a clone of the dry-run mirror (a local bare repository). **Not verified:** installing from the real mirror, and the `#<tag>` pin form (documented, not run); record the result in `CHANGES.md` after the first real sync.
