#!/bin/zsh
# Builds GlassEdge for Apple silicon and Intel, signs it, and puts it in build/GlassEdge.app.
#
# Signing with the same Apple Development certificate every time lets macOS keep the
# Accessibility permission after a rebuild. Without a certificate the app is signed ad hoc,
# and macOS asks for the permission again after each build.
set -euo pipefail
cd "${0:A:h}/.."

derived=$(mktemp -d)
trap 'rm -rf "$derived"' EXIT

if ! xcodebuild -project GlassEdge.xcodeproj -scheme GlassEdge -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath "$derived" \
  CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO build > "$derived/build.log" 2>&1; then
  grep -E 'error:' "$derived/build.log" | sort -u || tail -20 "$derived/build.log"
  exit 1
fi

identity=$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')
[[ -n $identity ]] || echo "No Apple Development certificate found, signing ad hoc."

app="$derived/Build/Products/Release/GlassEdge.app"
codesign --force --options runtime --timestamp=none --sign "${identity:--}" "$app"
codesign --verify --strict --deep "$app"

mkdir -p build
rm -rf build/GlassEdge.app
ditto "$app" build/GlassEdge.app
echo "Built $PWD/build/GlassEdge.app"
