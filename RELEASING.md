# Releasing

`main` is what the Omarchy plugin store verifies and what
`omarchy plugin add` gives new users. It only moves at release time.

## Branches

| Branch | Purpose |
| --- | --- |
| `main` | Released code. Protect it: no force-push, no deletion. |
| `staging` | Integration. Everything merges here first and is run on a real Omarchy machine. |
| `proton-release/lumo-X.Y.Z` | Opened only by the Proton release watch workflow. One per Proton release. |
| `feat/…`, `fix/…` | One change each, from `staging`, merged back with `--no-ff`. |

## One-time GitHub setup

All in the repository's **Settings**. Together they make the owner the only
person who can change anything, while anyone can still open issues.

**General**
- Features: **Issues** on. **Wiki**, **Discussions** and **Projects** off.
- Features > Pull requests: **Collaborators only**. With no collaborators,
  strangers can't open pull requests; the release watcher still can.
- Pull requests: **Automatically delete head branches** on, auto-merge off.

**Collaborators**
- Nobody. Only the owner can push, tag or release.

**Rules > Rulesets** (add the owner's admin role to the bypass list on both)
- *Protect main and staging*: target `main` and `staging`. Restrict
  deletions, block force pushes, require a pull request with 1 approval and
  Code Owner review, require the **Verify package** status check.
- *Owner-only release tags*: target tags matching `v*`. Restrict creations,
  updates and deletions.

**Actions > General**
- Actions permissions: **Allow enterprise, and select non-enterprise, actions
  and reusable workflows**, with only **Allow actions created by GitHub**
  ticked, and **Require actions to be pinned to a full-length commit SHA**.
- Workflow permissions: **Read repository contents**, and tick **Allow
  GitHub Actions to create and approve pull requests** (the watcher needs it).
- Fork pull request workflows: **Require approval for all external
  contributors**.

**Issues > Labels**
- Add `proton-official-release`, color `#6D4AFF`.

Then run the watcher once (Actions > Proton release watch > Run workflow) to
confirm it can still open its pull request with pull requests limited to
collaborators. Never add a `pull_request_target` or `issue_comment` workflow
with write permissions: either would let someone else act as the bot.

## A Proton release pull request

1. The watcher opens **🛡️ PROTON OFFICIAL RELEASE: Lumo X.Y.Z** into `staging`.
   Check it's genuine: author `github-actions[bot]`, label
   `proton-official-release`, branch `proton-release/lumo-X.Y.Z`, and only
   `pkg/` changed (no `.github/` or `scripts/` files). A green **Verify
   package** is expected but isn't proof on its own: a fork can edit the
   workflow it runs.
2. Read the `pkg/deb-control.txt` and `pkg/deb-contents.txt` diffs.
3. Test on Omarchy: `git fetch && git checkout proton-release/lumo-X.Y.Z`
   in the plugin folder, then `bash pkg/install.sh`, open Lumo, send a message.
4. Merge into `staging`, then cut a release below.

## Cutting a release

1. On `staging`: bump `version` in `manifest.json`, run
   `omarchy plugin validate .`, test once more.
2. Merge to `main` and tag:
   ```bash
   git checkout main && git merge --no-ff staging && git push
   git tag -a vX.Y.Z -m "OmaLumo X.Y.Z" && git push --tags
   gh release create vX.Y.Z --title "OmaLumo X.Y.Z" --notes-file <notes>
   ```
3. File the store's verify form for the new `main` commit:
   https://github.com/HANCORE-linux/omarchy-plugin-marketplace/issues/new?template=verify-plugin.yml

## Commits

Author and committer are the repository owner only. No co-author trailers.
