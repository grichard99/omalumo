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
  edits your Hyprland config files, and a config reload removes it.
- Writes one file of its own: `~/.local/state/omalumo/notified-version`,
  so an update notification shows once.

## The release pipeline

The **Proton release watch** workflow runs on GitHub every six hours with the
built-in `GITHUB_TOKEN` and no stored secrets. Every value it reads from
Proton's manifest is checked against a strict pattern, downloads are HTTPS
only with size and time limits, and nothing downloaded is executed. It can
only open a pull request into `staging`; a person reviews and merges.

The **Verify package** workflow fails any pull request that changes Proton's
key, and any pull request touching `pkg/` that wasn't opened by the release
watcher or the maintainer.
