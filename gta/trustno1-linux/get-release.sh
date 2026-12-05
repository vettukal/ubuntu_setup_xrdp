#!/bin/bash
# Download the prebuilt kc/trustno1 release assets from GitHub.
#
#   GH_TOKEN=<token> ./get-release.sh [dest-dir]     (default dest: ~/victory-bin)
#
# The repository is private: the plain /releases/download/ URL returns a login
# page, so this uses the API asset endpoint (Accept: application/octet-stream).
# Without GH_TOKEN it falls back to GITHUB_TOKEN, then to the token stored in
# ~/.bashrc by the setup (grep GITHUB_TOKEN).
#
# Afterwards: put victory.exe + dxcompiler.dll + dxil.dll together in
# $CARGO_TARGET_DIR/x86_64-pc-windows-gnullvm/release/ (or set VICTORY_EXE to
# the exe), and bcpack-tables.bin at ~/.local/share/victory/bcpack-tables.bin.
set -euo pipefail

TAG=${TAG:-trustno1-20261205}
REPO=${REPO:-vettukal/ubuntu_setup_xrdp}
DEST=${1:-$HOME/victory-bin}

TOKEN=${GH_TOKEN:-${GITHUB_TOKEN:-}}
if [[ -z $TOKEN ]]; then
    TOKEN=$(grep -oP "GITHUB_TOKEN='\K[^']+" "$HOME/.bashrc" 2>/dev/null | head -1 || true)
fi
if [[ -z $TOKEN ]]; then
    echo "no token: set GH_TOKEN=<token with repo read> (the release is in a private repo)" >&2
    exit 1
fi

mkdir -p "$DEST"
LIST=$(mktemp)
trap 'rm -f "$LIST"' EXIT

python3 - "$REPO" "$TAG" "$TOKEN" > "$LIST" <<'PY'
import json, sys, urllib.request
repo, tag, tok = sys.argv[1:4]
req = urllib.request.Request(
    f"https://api.github.com/repos/{repo}/releases/tags/{tag}",
    headers={"Authorization": f"token {tok}", "Accept": "application/vnd.github+json"})
rel = json.load(urllib.request.urlopen(req))
for a in rel["assets"]:
    print(a["id"], a["name"])
PY

while read -r id name; do
    echo "downloading $name ..."
    curl -fsSL -H "Authorization: token $TOKEN" \
        -H "Accept: application/octet-stream" \
        -o "$DEST/$name" \
        "https://api.github.com/repos/$REPO/releases/assets/$id"
done < "$LIST"

(cd "$DEST" && sha256sum -c <<'EOF'
a6fa6c3835099d651bd66534f45ed4c547e853908bd9b096ff2bfbd08264a4e0  victory.exe
518cca724267f5d89e1ab5610b70cdcb29311ed65bb9f20ce956f451e7245238  dxcompiler.dll
5f85c590a2580c261c8969d1667b8ffeb9bd4bb4e983e067ec880ae4e7039b85  dxil.dll
1f1d4760419202bb5672f0c428ce51e456b5d08fbaec8f371d043fd94e01c36b  bcpack-tables.bin
EOF
)

cat <<EOT

assets in $DEST (hashes verified)

next:
  mkdir -p "\${CARGO_TARGET_DIR:-\$HOME/vt}/x86_64-pc-windows-gnullvm/release" \\
           "\$HOME/.local/share/victory"
  cp "$DEST/victory.exe" "$DEST/dxcompiler.dll" "$DEST/dxil.dll" \\
     "\${CARGO_TARGET_DIR:-\$HOME/vt}/x86_64-pc-windows-gnullvm/release/"
  cp "$DEST/bcpack-tables.bin" "\$HOME/.local/share/victory/"

then see README.md (GE-Proton11-16, local.env, play.sh).
EOT
