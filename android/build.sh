#!/usr/bin/env bash
# Linux, Rust 1.91.1, NDK r27d, JDK 17. Signing is strictly opt-in.
set -euo pipefail
cd "$(dirname "$0")"
: "${ANDROID_HOME:?Set ANDROID_HOME to your SDK folder}"
mkdir -p libs build
bash face-models.sh
python3 ../native/stage.py build/stage
python3 ../native/books.py build/stage
cargo test --locked --manifest-path ../native/Cargo.toml
bash rust.sh
"${GRADLE:-./gradlew}" testDebugUnitTest assembleRelease
apk=build/outputs/apk/release/MiiPlaza-release-unsigned.apk
if [[ -n "${PLAZA_KEYSTORE:-}" ]]; then
    : "${PLAZA_PASSWORD_FILE:?Supply the absolute path to the password file}"
    signer="$ANDROID_HOME/build-tools/36.1.0/apksigner"
    signed=build/MiiPlaza-3.0.2.apk
    "$signer" sign --ks "$PLAZA_KEYSTORE" --ks-key-alias plaza --ks-pass "file:$PLAZA_PASSWORD_FILE" --out "$signed" "$apk"
    "$signer" verify --verbose --print-certs "$signed"
    (cd build && sha256sum MiiPlaza-3.0.2.apk > SHA256SUMS)
fi
