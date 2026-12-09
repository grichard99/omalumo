#!/bin/bash
# Opens the "PROTON OFFICIAL RELEASE" pull request after
# scripts/proton-release.sh check has verified and staged a new Lumo release.
# Runs only in the Proton release watch workflow, with the built-in token.
# Every value it writes was validated by proton-release.sh first.

set -euo pipefail

: "${VERSION:?}" "${PREVIOUS:?}" "${PUB_DATE:?}" "${SHA512:?}" "${RUN_URL:?}"
[[ $VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "bad VERSION" >&2; exit 1; }
[[ $SHA512 =~ ^[0-9a-f]{128}$ ]] || { echo "bad SHA512" >&2; exit 1; }

branch="proton-release/lumo-$VERSION"
label="proton-official-release"
title="🛡️ PROTON OFFICIAL RELEASE: Lumo $VERSION (signature verified)"

if git ls-remote --exit-code --heads origin "$branch" >/dev/null; then
  echo "$branch already exists; its pull request was opened on an earlier run."
  exit 0
fi

# Only pkg/ may change in a release pull request.
unexpected=$(git status --porcelain | awk '{print $2}' | grep -v '^pkg/' || true)
if [[ -n $unexpected ]]; then
  echo "Refusing: files outside pkg/ changed:" >&2
  echo "$unexpected" >&2
  exit 1
fi

# The label is made once by the maintainer (see RELEASING.md), so this job
# needs no permission to edit labels.

git switch -c "$branch"
git add pkg/
git -c user.name="github-actions[bot]" \
    -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
    commit -m "Proton official release: Lumo $VERSION" \
           -m "Proton published Lumo $VERSION on its official update server ($PUB_DATE)." \
           -m "Signature verified with Proton's updater key 3EA90D9888F25E1. sha512: $SHA512"
git push origin "$branch"

body=$(mktemp)
cat > "$body" <<EOF
> [!IMPORTANT]
> ## 🛡️ This is an official Proton release, not a request from a person
> Proton published **Lumo $VERSION** on its official update server. OmaLumo's release watcher found it,
> **verified Proton's signature on the file**, and opened this pull request automatically.
> No person wrote these changes.

### What Proton released

| | |
|---|---|
| **Version** | \`$PREVIOUS\` → **\`$VERSION\`** |
| **Published by Proton** | $PUB_DATE |
| **Download (Proton's server)** | https://lumo.protondownload.com/linux/$VERSION/Lumo_${VERSION}_amd64.deb |
| **Signature** | ✅ Valid, Proton's updater key \`3EA90D9888F25E1\` (the key in upstream \`src-tauri/tauri.conf.json\`) |
| **sha512 now pinned** | \`$SHA512\` |
| **Proton's minimum supported version** | ${MIN_SUPPORTED:-none given} |
| **Upstream changelog** | https://github.com/ProtonLumo/lumo-desktop/blob/master/changelog.md |
| **Watcher run** | $RUN_URL |

### How to know this pull request is genuine

- It was opened by **github-actions[bot]** from a branch named \`proton-release/lumo-$VERSION\`.
- It carries the **\`$label\`** label.
- It changes **only files in \`pkg/\`**: never \`.github/\`, \`scripts/\` or \`pkg/proton-lumo-updater.pub\`.
- The **Verify package** check passes on it (expected, but not proof alone: a fork can edit the check it runs).

A pull request that claims to be a Proton release but fails any of these is **not** from Proton. Close it.

### Before merging into staging

- [ ] Read the \`pkg/deb-control.txt\` diff: did Proton change the dependencies?
- [ ] Read the \`pkg/deb-contents.txt\` diff: any new files in the package?
- [ ] Skim the upstream changelog for this version.
- [ ] Install from this branch on an Omarchy machine (\`bash pkg/install.sh\`), open Lumo, sign in, send a message.
EOF

gh pr create --base staging --head "$branch" --title "$title" --label "$label" --body-file "$body"

# Pull requests opened with the built-in token start no workflows by
# themselves, so start the verify check on the new branch explicitly.
gh workflow run verify-package.yml --ref "$branch"
