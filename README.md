# OmaLumo

**Private AI, one keystroke away on Omarchy.**

```bash
omarchy plugin add https://github.com/grichard99/omalumo --enable
```

OmaLumo puts Proton's [Lumo](https://lumo.proton.me) in your bar. Press **Super + Shift + L** and Lumo slides down over your screen. Ask anything. Press it again and Lumo slides away, still running and ready for the next question.

<p align="center">
  <img src="docs/demo.gif" alt="Super + Shift + L slides Lumo down, a question gets answered, and Super + Shift + L slides it away" width="900">
</p>

## Why OmaLumo

### Installs like it was always part of Omarchy

OmaLumo is a native Omarchy plugin. One command adds it, a cat appears in your bar, and one click installs Proton's official Lumo app for you. No hunting for packages, no config files, no keybinds to write. Everything after that lives in the bar and the keyboard you already use.

<p align="center">
  <img src="docs/popup.png" alt="Lumo as a centered popup over the desktop, answering a question" width="720">
</p>

- **Smooth, native popup.** Lumo lives on its own Hyprland special workspace, the same trick as Omarchy's drop-down console, so it slides in already sized and centered, with no flicker and no window jumping around.
- **Omarchy's keys just work.** Super + F takes Lumo full screen, Super + T turns it into a normal tile, exactly as for every other app.
- **Feels like the rest of your desktop.** The bar icon and its settings card use your Omarchy theme and Omarchy's own plugin interface.
- **Stays out of your way.** Anything else that opens while Lumo is showing, like the browser for signing in, opens on your normal workspace instead of being hidden with Lumo.
- **Leaves your config alone.** OmaLumo never edits your Hyprland files. Its popup rule and shortcut exist only while the plugin runs, and go away the moment you disable or remove it.
- **Kept up to date, safely.** New Lumo releases are verified against Proton's own signature before they reach you, then the card offers a one-click update (see [How it works](#how-it-works)).

### Private AI from Proton

Most AI assistants are built on collecting your conversations. [Lumo](https://proton.me/lumo) is made by Proton, the team behind Proton Mail and Proton VPN, and it works the other way around:

- **No logs.** Proton keeps no record of what you ask or what Lumo answers. Once a reply is sent, the data is erased from Proton's servers.
- **Zero-access encryption.** Your saved chats are encrypted so only you can read them. Not Proton, not anyone else.
- **Never used for training.** Your conversations aren't used to train the models, and aren't shared with advertisers.
- **Open source.** Lumo's apps are open source, so anyone can check these claims.
- **European.** Proton is based in Switzerland, and Lumo is subject to GDPR. You can delete your data anytime.

### A solid free tier

Proton gives Lumo a solid free plan. A free Proton account gets you private AI chat with encrypted chat history, web search for up-to-date answers, and file uploads, with no credit card needed.

[Lumo Plus](https://proton.me/lumo/pricing) raises the limits on messages, history, image generation and projects, if you ever want more. OmaLumo works the same with either.

## Install in one command

```bash
omarchy plugin add https://github.com/grichard99/omalumo --enable
```

Then:

1. **Press Super + Shift + L.** The OmaLumo card opens with an **Install Lumo** button.
2. **Press Install Lumo.** A terminal opens, downloads Proton's official app, checks it, and asks for your password once.
3. **Press Super + Shift + L again.** Lumo slides down. Sign in with your Proton account when it asks, and start typing.

That's it. No config files to edit, no keys to bind.

Already have `lumo-bin` from the AUR? OmaLumo works with it, and offers to switch you to its own package of the same app.

## Super + Shift + L

That's the whole interface.

| Press | What happens |
| --- | --- |
| **Super + Shift + L** | Lumo slides down, centered, ready for you to type. Press again and it slides away. |
| Click the cat in your bar | Same thing, with the mouse. |
| **Super + F** | Lumo goes full screen. Press again to come back to the popup. |
| **Super + T** | Lumo becomes a normal tiled window. Press again for the popup. |
| Right click the cat | Your OmaLumo settings card (see [Settings](#settings)). |

Lumo stays running in the background, so it appears instantly every time, and your conversation is still there when you come back. The shortcut follows Omarchy's own Super + Shift app keys, and if you already use Super + Shift + L for something else, OmaLumo leaves your binding alone.

## Settings

Right click the cat in your bar to open the OmaLumo card. It shows Lumo's status and version, offers install and updates, and has three switches:

<p align="center">
  <img src="docs/card.png" alt="The OmaLumo card: status, Open Lumo, Full screen, Tile or popup, and switches for the popup, Super + Shift + L and notifications" width="390">
</p>

| Switch | On (default) | Off |
| --- | --- | --- |
| **Open as a popup** | Lumo slides down over your screen. | Lumo opens as a normal tiled window. |
| **Super + Shift + L** | The shortcut opens and hides Lumo. | The shortcut is removed. The cat still works. |
| **Notifications** | One notification when a Lumo update is ready. | No notifications. |

Changes apply immediately. No restart, no config file. The **Full screen** and **Tile or popup** buttons appear while Lumo is open.

## How it works

OmaLumo doesn't host, rebuild or modify Lumo. It installs **Proton's official Lumo desktop app**, the exact file Proton publishes, and proves it came from Proton before it ever reaches your machine.

```mermaid
flowchart LR
    P["Proton publishes<br/>Lumo X.Y.Z"] --> W["OmaLumo release watch<br/>(GitHub Action, every 12 hours)"]
    W --> S{"Proton's signature<br/>checked with minisign"}
    S -- "valid" --> I{"Package inspected:<br/>only Lumo's own files"}
    S -- "invalid" --> X["Rejected"]
    I -- "clean" --> PR["🛡️ PROTON OFFICIAL RELEASE<br/>pull request"]
    I -- "anything else" --> X
    PR --> R["Maintainer reviews<br/>and tests on Omarchy"]
    R --> U["Your card offers<br/>Update"]
```

1. **Proton's file, from Proton's server.** The package downloads `Lumo_<version>_amd64.deb` from `lumo.protondownload.com`, the same server Proton's own updater uses. It's never rehosted.
2. **Proton's signature, verified with [minisign](https://jedisct1.github.io/minisign/).** Proton signs every Lumo release with its private updater key. OmaLumo checks each new release against Proton's public key, built into its scripts and copied from Proton's own [source code](https://github.com/ProtonLumo/lumo-desktop/blob/master/src-tauri/tauri.conf.json). Without Proton's private key, nobody can make a file that passes, not even someone who broke into the download server.
3. **Inspected.** Proton's package may contain only Lumo's own files (the app, its launcher entry and its icons), all owned by root, with nothing unusual. Anything else stops the update until a person looks at it.
4. **Pinned.** The verified file's sha512 fingerprint is pinned in [`pkg/PKGBUILD`](pkg/PKGBUILD). When you install, `makepkg` refuses any download that doesn't match it byte for byte.

### Updates

The release watch checks Proton's official update feed every 12 hours, at 00:23 and 12:23 UTC. When Proton ships a new Lumo, it verifies the release as above and opens a clearly marked **🛡️ PROTON OFFICIAL RELEASE** pull request, impossible to confuse with a change from a person. Once it's reviewed and released, the cat in your bar lights up, you get one notification, and the card offers **Update**: one click, one password prompt.

## Security

- **No secrets in this repo.** The workflows use only GitHub's built-in token.
- **The widget never downloads anything and never asks for root.** Installs and updates run in a terminal you can see, where `makepkg` and `pacman` do the work.
- **Your sign-in is Proton's.** It happens in your own browser, and OmaLumo never sees it.
- **One person can change it.** Only the maintainer can push, tag or release, and pull requests are limited to the maintainer and the Proton release watcher. Everyone is welcome to open issues; see [CONTRIBUTING.md](CONTRIBUTING.md).

Details are in [SECURITY.md](SECURITY.md). Found a problem? Report it privately there.

## Uninstall

```bash
sudo pacman -Rns omalumo-lumo
omarchy plugin remove io.github.grichard99.omalumo
```

## More Proton for Omarchy

OmaProton VPN and OmaLumo are a set: Proton's privacy apps, built into Omarchy's bar the way Omarchy's own tools are. Same idea in both: Proton's official software, a native plugin, and nothing to configure by hand.

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="https://github.com/grichard99/omaproton-vpn"><img src="https://raw.githubusercontent.com/grichard99/omaproton-vpn/main/preview.png" alt="OmaProton VPN: a live world map and one click to connect"></a>
    </td>
    <td width="50%" valign="top">
      <a href="https://github.com/grichard99/omalumo"><img src="https://raw.githubusercontent.com/grichard99/omalumo/main/preview.png" alt="OmaLumo: Proton's Lumo AI as a popup over the desktop"></a>
    </td>
  </tr>
  <tr>
    <td valign="top">
      <a href="https://github.com/grichard99/omaproton-vpn"><strong>OmaProton VPN</strong></a><br>
      Proton VPN in your bar: a live world map, one click to connect, Kill Switch and NetShield, no terminal.
    </td>
    <td valign="top">
      <a href="https://github.com/grichard99/omalumo"><strong>OmaLumo</strong></a> (you are here)<br>
      Proton's private Lumo AI, one keystroke away: Super + Shift + L slides it in and out.
    </td>
  </tr>
</table>

```bash
omarchy plugin add https://github.com/grichard99/omaproton-vpn --enable
omarchy plugin add https://github.com/grichard99/omalumo --enable
```

## Unofficial

OmaLumo is a community plugin. It is not made, signed or supported by Proton. Lumo and Proton are trademarks of Proton AG. The app OmaLumo installs is Proton's own build, byte for byte.

## License

OmaLumo's own code is MIT. Lumo itself is Proton's, under GPL-3.0: [ProtonLumo/lumo-desktop](https://github.com/ProtonLumo/lumo-desktop).
