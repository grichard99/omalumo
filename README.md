# OmaLumo

Proton's [Lumo](https://lumo.proton.me) AI, built for [Omarchy](https://omarchy.org).

A Lumo icon in your bar. Click it and Lumo slides down over your screen; click again and it slides away, still running and ready. Right click for its status, install and updates. OmaLumo installs Proton's official Lumo desktop app for you, and only after checking that the file really came from Proton.

> **Unofficial.** OmaLumo is a community plugin. It is not made, signed or supported by Proton. Lumo and Proton are trademarks of Proton AG. The app OmaLumo installs is Proton's own build, byte for byte.

## Install

```bash
omarchy plugin add https://github.com/grichard99/omalumo --enable
```

A cat appears in your bar. Click it (or press **Super + Shift + L**) and press **Install Lumo**. A terminal opens, builds the package from `pkg/PKGBUILD`, and pacman asks for your password. Sign in to Lumo with your Proton account in your browser when it asks.

Already have `lumo-bin` from the AUR? OmaLumo works with it, and offers to switch you to its own package of the same app.

## Using it

| Do | What happens |
| --- | --- |
| Left click | Slides Lumo down over your screen, centered, with everything behind it dimmed, like Omarchy's Quake console. Click again to slide it away. It stays ready in the background, so it comes back instantly. |
| Right click | The OmaLumo card: version, install, update, and once Lumo is open, **Full screen** and **Tile or popup**. |
| Super + F / Super + T | Omarchy's own keys work on the popup too: full screen, or swap to a normal tile and back. |
| Super + Shift + L | Same as left click, in the style of Omarchy's other Super + Shift app keys. Skipped if you already use that key. Turn it off in the right-click card. |

Prefer Lumo as a normal tiled window? Turn off **Open as a popup** in the right-click card. The popup is a Hyprland special workspace of Lumo's own (`overlay.lua`), loaded into Hyprland while the plugin runs; it never edits your Hyprland config. Closing Lumo with its × sends it to its tray as usual, and the next click brings it back onto the overlay. Anything else that opens while Lumo is showing, like the browser for signing in, goes to your normal workspace instead of riding along with Lumo.

When a new Lumo release lands in OmaLumo, the icon lights up, you get one notification, and the card offers **Update**. Notifications can be turned off in the right-click card.

## Where Lumo comes from

OmaLumo never hosts or rebuilds Lumo. Everything about the app is in [`pkg/`](pkg/):

1. **Proton's file, from Proton's server.** `pkg/PKGBUILD` downloads `Lumo_<version>_amd64.deb` from `lumo.protondownload.com`, the same server Proton's own updater uses.
2. **Proton's signature, checked before anything changes.** Proton signs every release with its updater key (the public key is in upstream [`src-tauri/tauri.conf.json`](https://github.com/ProtonLumo/lumo-desktop/blob/master/src-tauri/tauri.conf.json), copied to `pkg/proton-lumo-updater.pub`). OmaLumo's release watcher verifies that signature with `minisign` before it will touch `pkg/`.
3. **A pinned fingerprint.** The verified file's sha512 is pinned in the PKGBUILD. `makepkg` refuses any download that doesn't match it exactly.
4. **Inspected.** The watcher refuses a package with files outside `/usr`, setuid files, symlinks or a different layout, and records Proton's dependency list and file list in `pkg/` so every change shows up in review.

## How updates reach you

```
Proton publishes Lumo X.Y.Z
  └─ Proton release watch (GitHub Action, every 6 hours)
       ├─ reads Proton's official update manifest
       ├─ downloads the .deb, verifies Proton's signature, inspects it
       └─ opens a "🛡️ PROTON OFFICIAL RELEASE" pull request into staging
            └─ maintainer reviews, tests on Omarchy, merges, releases to main
                 └─ omarchy plugin update → your card offers Update
```

Nothing updates without a person reviewing it. Release pull requests are easy to tell apart from anything a person sends: they come from `github-actions[bot]`, on a `proton-release/` branch, with the purple `proton-official-release` label, and change only `pkg/`.

## Security

- No credentials, tokens or secrets live in this repo, and the workflows use only GitHub's built-in token.
- The widget never downloads anything itself and never asks for root: installs run `pkg/install.sh` in a visible terminal, where `makepkg` and `pacman` do the work.
- Your Proton sign-in happens in your own browser, handled by Proton's app. OmaLumo never sees it.
- Pull requests that touch `pkg/` fail the **Verify package** check unless they come from the release watcher or the maintainer, and any change to Proton's key fails it outright.

Found a problem? See [SECURITY.md](SECURITY.md).

## License

OmaLumo's own code is MIT. Lumo itself is Proton's, under GPL-3.0: [ProtonLumo/lumo-desktop](https://github.com/ProtonLumo/lumo-desktop).
