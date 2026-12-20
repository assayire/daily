#!/bin/zsh
# Build a Release Daily.app and pack it the usual Mac way:
# a compressed disk image containing the app and a shortcut to /Applications.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
derived="$root/build"
configuration="Release"
volume="Daily"

xcodebuild \
  -project "$root/Daily.xcodeproj" \
  -scheme Daily \
  -configuration "$configuration" \
  -derivedDataPath "$derived" \
  CODE_SIGN_IDENTITY="-" \
  build

app="$derived/Build/Products/$configuration/Daily.app"
if [[ ! -d "$app" ]]; then
  echo "Built app not found at $app" >&2
  exit 1
fi

# Sparkle is signed on its own. The hardened runtime then refuses to load it
# on any Mac but the one that built the app. This entitlement lets Daily load it.
codesign --force --sign - --options runtime \
  --entitlements "$root/Daily/Daily.entitlements" \
  "$app"
if ! codesign -d --entitlements :- "$app" 2>/dev/null | grep -q 'com.apple.security.cs.disable-library-validation'; then
  echo "Daily was signed without permission to load Sparkle. Another Mac will refuse to open it." >&2
  exit 1
fi

version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"

stage="$(mktemp -d)"
volume_path="/Volumes/$volume"
out_dir="$root/build/dmg"
rw="$out_dir/Daily-rw.dmg"
final="$out_dir/Daily-${version}.dmg"
mkdir -p "$out_dir"
rm -f "$rw" "$final"

cleanup() {
  if [[ -d "$volume_path" ]]; then
    hdiutil detach "$volume_path" -quiet || hdiutil detach "$volume_path" -force || true
  fi
  rm -rf "$stage" "$rw"
}
trap cleanup EXIT

ditto "$app" "$stage/Daily.app"
ln -s /Applications "$stage/Applications"

# Extra room so Finder can write the window layout onto the image.
megabytes="$(du -sm "$stage" | awk '{print $1}')"
megabytes=$((megabytes + 16))
hdiutil create \
  -size "${megabytes}m" \
  -fs HFS+ \
  -volname "$volume" \
  -ov \
  "$rw" >/dev/null

hdiutil attach -readwrite -noverify -noautoopen "$rw" >/dev/null

ditto "$stage/Daily.app" "$volume_path/Daily.app"
ln -s /Applications "$volume_path/Applications"

# Icon positions are stored in the image. GitHub's Mac runners have no Finder
# session, and locally we skip quietly if Finder will not automate.
if [[ -z "${CI:-}" ]]; then
osascript <<EOF &
tell application "Finder"
  tell disk "$volume"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {240, 120, 800, 480}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 96
    set position of item "Daily.app" of container window to {140, 180}
    set position of item "Applications" of container window to {420, 180}
    update without registering applications
    delay 1
    close
  end tell
end tell
EOF
layout_pid=$!
for _ in {1..8}; do
  if ! kill -0 "$layout_pid" 2>/dev/null; then
    break
  fi
  sleep 1
done
if kill -0 "$layout_pid" 2>/dev/null; then
  kill "$layout_pid" 2>/dev/null || true
  wait "$layout_pid" 2>/dev/null || true
  echo "Finder did not set the window layout. The disk image still contains Daily and Applications."
fi
fi

sync
hdiutil detach "$volume_path" >/dev/null

hdiutil convert "$rw" -format UDZO -imagekey zlib-level=9 -o "$final" >/dev/null
rm -f "$rw"

echo "Wrote $final"
