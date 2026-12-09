# pkg/

Everything about the Lumo app OmaLumo installs lives here.

| File | What it is | Who changes it |
| --- | --- | --- |
| `PKGBUILD` | Builds `omalumo-lumo` from Proton's `.deb`, pinned by sha512. | The release watcher (`pkgver`, `sha512sums`); the maintainer for anything else. |
| `install.sh` | What the widget's Install button runs in a terminal. | Maintainer. |
| `proton-lumo-updater.pub` | Proton's updater public key, from upstream `src-tauri/tauri.conf.json`. | Nobody. CI fails if it changes. |
| `Lumo_amd64.deb.minisig` | Proton's signature for the pinned `.deb`, from Proton's manifest. | The release watcher. |
| `proton-release.json` | Version, date, URL and sha512 of the pinned release. | The release watcher. |
| `deb-control.txt` | Proton's package metadata, including its dependency list. | The release watcher. |
| `deb-contents.txt` | Every file in Proton's package. | The release watcher. |

Check what's pinned yourself (needs `minisign`, `jq`, `curl`):

```bash
bash scripts/proton-release.sh verify
```
