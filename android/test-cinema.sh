#!/usr/bin/env bash
# On a test device with the signed Mii Plaza APK installed. Requires JDK 17,
# platform-tools, Android SDK platform 26+ and build-tools with d8.
set -euo pipefail
cd "$(dirname "$0")"
: "${ANDROID_HOME:?Require ANDROID_HOME}"
platform=$(find "$ANDROID_HOME/platforms" -name android.jar | sort -V | tail -1)
d8=$(find "$ANDROID_HOME/build-tools" -type f -name d8 | sort -V | tail -1)
out=$(mktemp -d)
dest="/data/local/tmp/cinema-check-$$"
cleanup() {
  rm -rf "$out"
  if [[ ${1:-} != --compile-only ]]; then
    adb shell rm -f "$dest.dex" "$dest.mp4" || true
  fi
}
trap 'cleanup "$@"' EXIT
javac --release 8 -classpath "$platform" -d "$out" checks/CinemaCheck.java
"$d8" --min-api 26 --lib "$platform" --output "$out" "$out/fr/corbetq/plaza/checks/CinemaCheck.class"
if [[ ${1:-} == --compile-only ]]; then exit 0; fi
apk=$(adb shell pm path fr.corbetq.plaza | tr -d '\r' | sed -n 's/^package:\(.*base.apk\)$/\1/p')
[[ $apk == /data/app/*/base.apk ]]
adb push "$out/classes.dex" "$dest.dex"
adb shell chmod 444 "$dest.dex"
timeout 70 adb shell "CLASSPATH='$dest.dex:$apk' app_process /system/bin fr.corbetq.plaza.checks.CinemaCheck '$dest.mp4'" | tee "$out/log"
grep -q CINEMA_OK "$out/log"
