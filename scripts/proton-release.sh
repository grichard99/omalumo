#!/bin/bash
# Proton Lumo release tooling for OmaLumo. Needs curl, jq, minisign, ar, tar
# and sha512sum. Uses no tokens or secrets: everything it reads is public.
#
#   scripts/proton-release.sh check    Read Proton's official update manifest.
#                                      If Proton published a newer Linux
#                                      release, download it, verify Proton's
#                                      signature, inspect it, and update pkg/.
#   scripts/proton-release.sh verify   Re-check what pkg/ pins today: download
#                                      that .deb, confirm the pinned sha512 and
#                                      Proton's signature still match.
#
# Every value taken from Proton's manifest is validated against a strict
# pattern before it is used, and nothing downloaded is ever executed.
#
# When GITHUB_OUTPUT is set, `check` writes: updated, version, previous,
# pub_date, sha512, min_supported.

set -euo pipefail

readonly MANIFEST_URL="https://lumo.protondownload.com/desktop/linux/latest.json"
readonly DOWNLOAD_BASE="https://lumo.protondownload.com/linux"
# Proton's updater key, copied from upstream src-tauri/tauri.conf.json. The
# verify workflow fails any pull request that changes this file.
readonly PROTON_KEY_ID="3EA90D9888F25E1"

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
pkg="$root/pkg"
pkgbuild="$pkg/PKGBUILD"
pubkey="$pkg/proton-lumo-updater.pub"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

die() { echo "proton-release: $*" >&2; exit 1; }
out() { if [[ -n ${GITHUB_OUTPUT:-} ]]; then echo "$1=$2" >> "$GITHUB_OUTPUT"; fi; }

# fetch <url> <max bytes> <max seconds> <file>: HTTPS only, redirects only to HTTPS.
fetch() {
  curl --fail --silent --show-error --proto '=https' --proto-redir '=https' --tlsv1.2 \
       --location --max-redirs 3 --connect-timeout 15 --max-time "$3" \
       --max-filesize "$2" --output "$4" "$1"
}

pinned() { sed -n "s/^$1=//p" "$pkgbuild" | head -n1; }
pinned_sha512() { sed -n "s/^sha512sums=('\([0-9a-f]\{128\}\)')$/\1/p" "$pkgbuild"; }

valid_version() { [[ $1 =~ ^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$ ]]; }
deb_name() { echo "Lumo_$1_amd64.deb"; }
deb_url() { echo "$DOWNLOAD_BASE/$1/$(deb_name "$1")"; }

# verify_signature <deb> <minisig> <version>: Proton's key, and the signed
# trusted comment must name exactly this file.
verify_signature() {
  [[ $(sed -n 1p "$pubkey") == "untrusted comment: minisign public key: $PROTON_KEY_ID" ]] \
    || die "pkg/proton-lumo-updater.pub is not Proton's key $PROTON_KEY_ID"
  local trusted
  trusted=$(minisign -V -Q -p "$pubkey" -m "$1" -x "$2") \
    || die "Proton's signature does NOT verify for $(basename "$1")"
  [[ $trusted =~ (^|[[:space:]])file:$(deb_name "$3")$ ]] \
    || die "signature is valid but signs a different file: $trusted"
  echo "Signature OK: Proton key $PROTON_KEY_ID ($trusted)"
}

# inspect_deb <deb> <version>: the shape the PKGBUILD expects, nothing odd inside.
inspect_deb() {
  local deb=$1 version=$2
  local members
  members=$(ar t "$deb" | tr '\n' ' ')
  [[ $members == "debian-binary control.tar.gz data.tar.gz " ]] \
    || die "unexpected .deb layout: $members (the PKGBUILD extracts data.tar.gz)"

  # Debian tools write members as "control" or "./control"; accept either.
  local member
  member=$(ar p "$deb" control.tar.gz | tar -tzf - | grep -xE '(\./)?control' | head -n1) \
    || die "no control file in the .deb"
  ar p "$deb" control.tar.gz | tar -xzOf - "$member" > "$work/control" \
    || die "cannot read the .deb control file"
  grep -qx "Package: lumo" "$work/control" || die "control: package is not 'lumo'"
  grep -qx "Version: $version" "$work/control" || die "control: version is not $version"
  grep -qx "Architecture: amd64" "$work/control" || die "control: architecture is not amd64"

  # Paths are normalized to drop a leading "./" so either style compares alike.
  ar p "$deb" data.tar.gz | tar -tvzf - | sed -E 's#[[:space:]]\./# #; s#[[:space:]]\./?$# .#' > "$work/listing" \
    || die "cannot list data.tar.gz"
  # Paths must stay inside usr/, with no .. and no setuid or setgid bits.
  awk '{print $NF}' "$work/listing" | grep -vxE 'usr(/.*)?|\.' \
    && die "files outside /usr in the .deb (listed above)"
  awk '{print $NF}' "$work/listing" | grep -E '(^|/)\.\.(/|$)' \
    && die "a path with .. in the .deb"
  awk '$1 ~ /[sS]/ {print}' "$work/listing" | grep . \
    && die "setuid or setgid file in the .deb"
  awk '$1 ~ /^l/ {print}' "$work/listing" | grep . \
    && die "symlink in the .deb; review by hand before trusting it"
  return 0
}

cmd_check() {
  fetch "$MANIFEST_URL" 65536 60 "$work/latest.json"

  local version pub_date url sig min
  version=$(jq -er '.version | strings' "$work/latest.json") || die "manifest has no version"
  pub_date=$(jq -er '.pub_date | strings' "$work/latest.json") || die "manifest has no pub_date"
  url=$(jq -er '.platforms["linux-x86_64-deb"].url | strings' "$work/latest.json") || die "manifest has no .deb"
  sig=$(jq -er '.platforms["linux-x86_64-deb"].signature | strings' "$work/latest.json") || die "manifest has no signature"
  min=$(jq -r '.minimum_supported_version // "" | strings' "$work/latest.json")

  valid_version "$version" || die "manifest version is malformed"
  [[ $pub_date =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] || die "pub_date is malformed"
  [[ -z $min ]] || valid_version "$min" || die "minimum_supported_version is malformed"
  [[ $url == "$(deb_url "$version")" ]] || die "unexpected download URL in the manifest"
  [[ ${#sig} -lt 4096 && $sig =~ ^[A-Za-z0-9+/=]+$ ]] || die "signature is malformed"

  local current
  current=$(pinned pkgver)
  valid_version "$current" || die "PKGBUILD pkgver is malformed"
  out previous "$current"
  out version "$version"

  if [[ $version == "$current" ]] || [[ $(printf '%s\n%s\n' "$current" "$version" | sort -V | tail -n1) != "$version" ]]; then
    echo "Up to date: pinned $current, Proton's latest is $version."
    out updated false
    return 0
  fi
  echo "Proton published Lumo $version (pinned: $current). Verifying..."

  local deb="$work/$(deb_name "$version")"
  fetch "$url" 314572800 600 "$deb"
  printf '%s' "$sig" | base64 -d > "$work/new.minisig" || die "signature is not base64"
  verify_signature "$deb" "$work/new.minisig" "$version"
  inspect_deb "$deb" "$version"

  local sha
  sha=$(sha512sum "$deb" | cut -d' ' -f1)

  # Only now, with everything verified, touch pkg/.
  sed -i -e "s/^pkgver=.*/pkgver=$version/" \
         -e "s/^pkgrel=.*/pkgrel=1/" \
         -e "s/^sha512sums=.*/sha512sums=('$sha')/" "$pkgbuild"
  cp "$work/new.minisig" "$pkg/Lumo_amd64.deb.minisig"
  grep -E '^(Package|Version|Architecture|Depends|Recommends):' "$work/control" > "$pkg/deb-control.txt"
  awk '{print $1, $3, $NF}' "$work/listing" | sort -k3 > "$pkg/deb-contents.txt"
  jq -n --arg version "$version" --arg pub_date "$pub_date" --arg url "$url" \
        --arg sha512 "$sha" --arg min "$min" --arg key "$PROTON_KEY_ID" --arg manifest "$MANIFEST_URL" \
        '{version: $version, pub_date: $pub_date, url: $url, sha512: $sha512,
          minimum_supported_version: $min, signed_by_proton_key: $key, manifest: $manifest}' \
        > "$pkg/proton-release.json"

  [[ $(pinned pkgver) == "$version" && $(pinned_sha512) == "$sha" ]] || die "PKGBUILD update failed"

  out updated true
  out pub_date "$pub_date"
  out sha512 "$sha"
  out min_supported "$min"
  echo "pkg/ now pins Lumo $version."
}

cmd_verify() {
  local version sha
  version=$(pinned pkgver)
  sha=$(pinned_sha512)
  valid_version "$version" || die "PKGBUILD pkgver is malformed"
  [[ -n $sha ]] || die "PKGBUILD sha512sums is not a single sha512"
  grep -qF "source=(\"Lumo_\${pkgver}_amd64.deb::$DOWNLOAD_BASE/\${pkgver}/Lumo_\${pkgver}_amd64.deb\")" "$pkgbuild" \
    || die "PKGBUILD source is not Proton's download URL"
  [[ $(jq -r .version "$pkg/proton-release.json") == "$version" ]] || die "proton-release.json disagrees with PKGBUILD"
  [[ $(jq -r .sha512 "$pkg/proton-release.json") == "$sha" ]] || die "proton-release.json sha512 disagrees with PKGBUILD"

  local deb="$work/$(deb_name "$version")"
  fetch "$(deb_url "$version")" 314572800 600 "$deb"
  [[ $(sha512sum "$deb" | cut -d' ' -f1) == "$sha" ]] || die "Proton's file does not match the pinned sha512"
  echo "sha512 OK: matches PKGBUILD"
  verify_signature "$deb" "$pkg/Lumo_amd64.deb.minisig" "$version"
  inspect_deb "$deb" "$version"
  echo "Lumo $version: pinned package verified."
}

case ${1:-} in
  check) cmd_check ;;
  verify) cmd_verify ;;
  *) echo "usage: $0 check|verify" >&2; exit 2 ;;
esac
