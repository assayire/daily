#!/bin/zsh
# Sign the disk image Sparkle just built and write appcast.xml beside it.
# The private key is SPARKLE_ED_PRIVATE_KEY (a GitHub Actions secret). It is never written into the repo.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
tools_version="2.11.0"
tools="/tmp/sparkle-${tools_version}"

app="$root/build/Build/Products/Release/Daily.app"
if [[ ! -d "$app" ]]; then
  echo "Built app not found at $app. Run scripts/make-dmg.sh first." >&2
  exit 1
fi

marketing="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
dmg="$root/build/dmg/Daily-${marketing}.dmg"
if [[ ! -f "$dmg" ]]; then
  echo "Disk image not found at $dmg" >&2
  exit 1
fi

if [[ -z "${SPARKLE_ED_PRIVATE_KEY:-}" ]]; then
  echo "SPARKLE_ED_PRIVATE_KEY is not set, so the update feed was not signed." >&2
  echo "Save the key with: GH_HOST=github.com gh secret set SPARKLE_ED_PRIVATE_KEY -R assayire/daily < ~/.config/daily/sparkle-ed25519-private-key" >&2
  exit 1
fi

if [[ ! -x "$tools/bin/generate_appcast" ]]; then
  archive="/tmp/Sparkle-${tools_version}.tar.xz"
  curl -fsSL -o "$archive" "https://github.com/sparkle-project/Sparkle/releases/download/${tools_version}/Sparkle-${tools_version}.tar.xz"
  mkdir -p "$tools"
  tar -xf "$archive" -C "$tools"
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp "$dmg" "$work/Daily-${marketing}.dmg"

tag="v${marketing}"
feed="$root/build/dmg/appcast.xml"
key="$(printf '%s' "$SPARKLE_ED_PRIVATE_KEY" | tr -d '[:space:]')"
printf '%s' "$key" | "$tools/bin/generate_appcast" \
  --ed-key-file - \
  --download-url-prefix "https://github.com/assayire/daily/releases/download/${tag}/" \
  --link "https://github.com/assayire/daily/releases" \
  --maximum-deltas 0 \
  -o "$feed" \
  "$work"

echo "Wrote $feed"
