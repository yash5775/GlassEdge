#!/bin/zsh
# Publishes a new version of GlassEdge on GitHub. The website's Download button and the Update button
# in the app then find it by themselves.
#
# Before: raise the version in Xcode, choose Product > Archive, then Distribute App > Direct Distribution,
# and wait until Xcode says "Ready to distribute".
#
# Usage: scripts/release.sh "What is new in this version"
#        scripts/release.sh --try    makes the DMG in build/ and publishes nothing
set -euo pipefail
cd "${0:A:h}/.."

(( $# )) || { echo "Say what is new, for example: scripts/release.sh 'Faster window swipes'"; exit 1; }
notes=$1

# Xcode keeps the app that Apple approved in the archive.
approved=(~/Library/Developer/Xcode/Archives/*/*/Submissions/*/GlassEdge.app(N/om))
(( $#approved )) || { echo "No approved app found. Use Distribute App > Direct Distribution in Xcode first."; exit 1; }
app=$approved[1]
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")

if ! xcrun stapler validate -q "$app" || ! spctl --assess "$app"; then
  echo "Apple hasn't approved GlassEdge $version yet. Wait until Xcode says \"Ready to distribute\"."
  exit 1
fi

mkdir -p build
rm -f build/GlassEdge.dmg
uvx dmgbuild@2.0.0 -s scripts/dmg/settings.py -D app="$app" GlassEdge build/GlassEdge.dmg > /dev/null
echo "Made build/GlassEdge.dmg with GlassEdge $version."
[[ $notes != --try ]] || exit 0

if gh release view "v$version" > /dev/null 2>&1; then
  echo "GlassEdge $version is on GitHub already. Raise the version in Xcode and archive again."
  exit 1
fi
read -q "?Publish GlassEdge $version for everybody? (y/n) " || { echo; exit 1; }
echo
# The app and the website look for a file with exactly this name.
gh release create "v$version" build/GlassEdge.dmg --title "GlassEdge $version" --notes "$notes" --latest
