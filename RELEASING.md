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

Right after creating the repository, run:

```bash
bash scripts/github-lockdown.sh grichard99/omalumo
```

It makes the owner the only person who can change anything, and prints the
state so you can check it:

- Issues open to everyone. Pull requests limited to collaborators (there are
  none), so strangers can't open them. No wiki, projects or discussions.
- `main` and `staging`: changes only through a pull request with the code
  owner's review and a passing **Verify package**; no force-push or deletion.
  Only the owner (the admin role) can bypass.
- `v*` tags: only the owner can create, move or delete them. Releases need
  write access, which only the owner has.
- Actions: read-only token by default, allowed to open the watcher's pull
  requests, and workflows from anyone outside the repo wait for approval.
- The `proton-official-release` label.

Never add collaborators, and never add a `pull_request_target` or
`issue_comment` workflow with write permissions: either would let someone
else act as the bot. Run the watcher once afterwards
(`gh workflow run proton-release-watch.yml`) to confirm it can still open
its pull request.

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
