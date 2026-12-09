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

## A Proton release pull request

1. The watcher opens **🛡️ PROTON OFFICIAL RELEASE: Lumo X.Y.Z** into `staging`.
   Check it's genuine: author `github-actions[bot]`, label
   `proton-official-release`, only `pkg/` changed, **Verify package** green.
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
