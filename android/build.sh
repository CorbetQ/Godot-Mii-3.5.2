#!/usr/bin/env bash
# Build the Godot data bundle and Android host. Signing is strictly opt-in.
set -euo pipefail
cd "$(dirname "$0")"
: "${ANDROID_HOME:?Set ANDROID_HOME to your SDK folder}"
engine="${GODOT:-godot}"
"$engine" --version | grep -q '^4\.7\.2\.' || { echo 'Godot 4.7.2 required'; exit 1; }
mkdir -p libs build
bash face-models.sh
if [ ! -f libs/godot.aar ]; then
    curl -fL --retry 3 https://github.com/godotengine/godot/releases/download/4.7.2-stable/godot-lib.4.7.2.stable.template_release.aar -o libs/godot.aar
fi
echo '8791eecfe7c96a4de2d188a0bccfe9b83b92589a5a6825847473416a990e8629  libs/godot.aar' | sha256sum -c -
"$engine" --headless --path ../mobile --import
"$engine" --headless --path ../mobile -s tests/check.gd
"$engine" --headless --path ../mobile -s tests/assets.gd
"$engine" --headless --path ../mobile --export-pack Android "$PWD/build/mobile.zip"
rm -rf src/main/assets
mkdir -p src/main/assets
# Godot ZIP entries carry a fixed timestamp. Refresh it for Gradle incremental builds.
unzip -DD -qo build/mobile.zip -d src/main/assets
# Keep the raw GLBs and PNGs. Godot's editor imports would replace them
# with scene/texture files that the portrait reader cannot verify.
source_dir=../mods/Timimimi.Mii/Assets/Mii
mkdir -p src/main/assets/portraits
cp "$source_dir"/AFLResHigh_2_3_shape/*.glb "$source_dir"/AFLResHigh_2_3_texture/*.png src/main/assets/portraits/
"${GRADLE:-./gradlew}" testDebugUnitTest assembleRelease
apk=build/outputs/apk/release/MiiPlaza-release-unsigned.apk
"$engine" --headless --path ../mobile -s tests/package.gd -- "$PWD/$apk"
if [[ -n "${PLAZA_KEYSTORE:-}" ]]; then
    : "${PLAZA_PASSWORD_FILE:?Supply the absolute path to the password file}"
    signer="$ANDROID_HOME/build-tools/36.1.0/apksigner"
    signed=build/MiiPlaza-2.0.11.apk
    "$signer" sign --ks "$PLAZA_KEYSTORE" --ks-key-alias plaza --ks-pass "file:$PLAZA_PASSWORD_FILE" --out "$signed" "$apk"
    "$signer" verify --verbose --print-certs "$signed"
    (cd build && sha256sum MiiPlaza-2.0.11.apk > SHA256SUMS)
fi
