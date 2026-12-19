#!/bin/zsh
set -eu
cert=4156FA60F24D44971221D64B29F28E8EC9FDADA5
app="${1:-/Applications/Fabriklicht.app}"
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == local.fabriklicht.G513 ]] || exit 1
req="identifier \"local.fabriklicht.G513\" and certificate leaf = H\"$cert\""
codesign --force --timestamp=none --sign "$cert" -r="designated => $req" "$app"
codesign --verify --strict -R="$req" "$app"
codesign -dr - "$app"
