#!/usr/bin/env bash
# Check the public build before it leaves the signing computer and again on Actions.
set -euo pipefail
cd "$(dirname "$0")/.."
folder="$(realpath "$1")"
version=$(awk -F"'" '/^[ ]*versionName /{print $2}' android/build.gradle)
code=$(awk '/^[ ]*versionCode /{print $2}' android/build.gradle)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $code =~ ^[0-9]+$ ]]
sdk="$ANDROID_HOME/build-tools/${BUILD_TOOLS_VERSION:-36.1.0}"
apk="MiiPlaza-$version.apk"
cd "$folder"
sha256sum "$apk" | diff - SHA256SUMS
unzip -Z1 "$apk" > /dev/null
if unzip -Z1 "$apk" | grep -Ei 'godot|[.]pck$|[.]gd[c]?$|[.]import$|default[.]mp3|[.]mp3(str)?$'; then
    echo 'La piste personnelle doit rester hors de GitHub.' >&2
    exit 1
fi
"$sdk/aapt" dump badging "$apk" | grep -F "package: name='fr.corbetq.plaza' versionCode='$code' versionName='$version' "
"$sdk/apksigner" verify --print-certs "$apk" | grep -Fx 'Signer #1 certificate SHA-256 digest: e515a81e7bd55ac36a7f266fecd4e17c69e743bd337858214167c1d0d62c2e85'
