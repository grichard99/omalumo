# Security

## Reporting a vulnerability

Use GitHub's private vulnerability reporting for this repository:

**https://github.com/grichard99/omalumo/security/advisories/new**

It goes only to the maintainer. Please include what you found, how to
reproduce it, and what you think the impact is. Please don't open a public
issue for anything that could affect what gets installed on a user's machine.

Bugs in Lumo itself belong to Proton: https://github.com/ProtonLumo/lumo-desktop

## What OmaLumo does and doesn't do

- Installs only Proton's own build of Lumo, downloaded from
  `lumo.protondownload.com` and pinned by sha512 in `pkg/PKGBUILD`.
- Changes that pin only after verifying Proton's signature with Proton's
  updater key (`pkg/proton-lumo-updater.pub`, key id `3EA90D9888F25E1`).
- Stores no credentials, tokens or account data. Lumo's sign-in runs in
  your browser and is handled by Proton's app.
- Never asks for root itself. Installing runs `pkg/install.sh` in a
  visible terminal, where `makepkg` and `pacman` ask for your password.
- Makes no network requests from the widget. The only downloads happen in
  that terminal, by `makepkg`.
- Loads `overlay.lua` into Hyprland at runtime with `hyprctl eval`: one window
  rule (Lumo floats, centered, on its own special workspace) and one
  listener that shows that workspace when Lumo starts from a click and moves
  any other app that opens there back to your normal workspace, plus the
  Super+Shift+L binding (only if that key is free). It never
  edits your Hyprland config files. Disabling or removing the plugin removes the
  listener, the rule and the binding and puts the overlay away, so nothing
  of OmaLumo acts on windows afterwards. A config reload clears them too.
  Updating from 0.1.0, whose listener can't be removed directly, never
  reloads Hyprland on its own: the card offers **Finish update**, and the
  user's next config reload or login clears it.
- Writes one file of its own: `~/.local/state/omalumo/notified-version`,
  so an update notification shows once.

## The release pipeline

The **Proton release watch** workflow runs on GitHub every 12 hours with the
built-in `GITHUB_TOKEN` and no stored secrets. Every value it reads from
Proton's manifest is checked against a strict pattern, downloads are HTTPS
only with size and time limits, and nothing downloaded is executed. It can
only open a pull request into `staging`; a person reviews and merges.

Every check is built so that nothing in `pkg/` can say more than "this exact
Proton file":

- `pkg/PKGBUILD` is generated from a template inside
  `scripts/proton-release.sh`, and `verify` fails if it differs by a single
  character. A pull request can't slip an extra download or command into it.
- Proton's full public key is a constant in the script. Signatures are
  checked against that constant, never against a file a pull request could
  swap.
- Proton's package may contain only its five known files (the app, its
  launcher entry and three icons), plain files and folders owned by root,
  with no setuid bits and nothing group- or world-writable. A new file in a
  future Lumo stops the watcher until the maintainer has looked at it.
- `makepkg` unpacks it with `--no-same-owner`, so ownership never comes from
  the archive.

The **Verify package** workflow re-runs all of that on every pull request,
and fails one that changes the package, scripts, workflows or plugin code
(`*.qml`, `*.lua`) unless the release watcher or the maintainer opened it.
On a pull request, GitHub runs the pull request's own copy of the workflow,
so that green check is a convenience, not proof. What actually protects
users is review: `.github/CODEOWNERS` makes the maintainer a required
reviewer of every file, branch protection on `staging` and `main` requires
that review, and workflows from outside contributors need the maintainer's
approval before they run.
