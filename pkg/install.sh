#!/bin/bash
# Builds and installs omalumo-lumo from the PKGBUILD beside this script.
# Run by the OmaLumo widget in a floating terminal, or by hand:
#   bash ~/.config/omarchy/plugins/io.github.grichard99.omalumo/pkg/install.sh
#
# makepkg downloads Proton's .deb, refuses it unless its sha512 matches the
# one pinned in the PKGBUILD, and pacman asks for your password to install.
# The build happens in a throwaway folder, so the plugin folder stays clean.

set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d -t omalumo-build.XXXXXX)
trap 'rm -rf "$work"' EXIT

cp "$here/PKGBUILD" "$work/"
cd "$work"

echo "OmaLumo: installing Proton's Lumo desktop app"
echo "Source:  $(grep -m1 -o 'https://lumo.protondownload.com/[^"]*' PKGBUILD | sed "s/\${pkgver}/$(sed -n 's/^pkgver=//p' PKGBUILD)/g")"
echo

if makepkg --syncdeps --install --cleanbuild --needed; then
  echo
  echo "Lumo is installed. You can close this window."
  notify-send -a OmaLumo "Lumo installed" "Click the Lumo icon in the bar to open it." 2>/dev/null || true
else
  status=$?
  echo
  echo "Install did not finish (exit $status). Nothing was changed if pacman did not run."
  read -rp "Press Enter to close."
  exit "$status"
fi
