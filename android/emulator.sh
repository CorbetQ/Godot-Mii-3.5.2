#!/usr/bin/env bash
# Run only in a clean, disposable CI runner.
set -euo pipefail
: "${RUNNER_TEMP:?Use an ephemeral runner}"
export PATH="$ANDROID_HOME/platform-tools:$PATH"
tools="$ANDROID_HOME/cmdline-tools/latest/bin"
echo "Installing Android 30 test image"
"$tools/sdkmanager" "system-images;android-30;default;x86_64" emulator platform-tools
echo no | "$tools/avdmanager" create avd --force --name plaza --package 'system-images;android-30;default;x86_64'
avd="${ANDROID_AVD_HOME:-${ANDROID_USER_HOME:-$HOME/.android}/avd}/plaza.avd/config.ini"
if [[ -f "$avd" ]]; then
    sed -i '/^disk.dataPartition.size/d' "$avd"
    echo disk.dataPartition.size=8192M >> "$avd"
fi
sdk="$ANDROID_HOME/build-tools/36.1.0"
keytool -genkeypair -keystore "$RUNNER_TEMP/test.p12" -storepass testonly -alias test -dname CN=CI -keyalg RSA -validity 2
"$sdk/apksigner" sign --ks "$RUNNER_TEMP/test.p12" --ks-pass pass:testonly --out "$RUNNER_TEMP/test.apk" android/build/outputs/apk/release/MiiPlaza-release-unsigned.apk
sudo chgrp "$(id -gn)" /dev/kvm
sudo chmod g+rw /dev/kvm
"$ANDROID_HOME/emulator/emulator" -avd plaza -no-window -no-audio -no-snapshot -no-boot-anim -gpu swiftshader_indirect -skin 720x1480 -memory 2048 -no-metrics >"$RUNNER_TEMP/emu.log" 2>&1 &
report() {
    adb logcat -d -t 2000 2>/dev/null | grep -E "FATAL EXCEPTION| E AndroidRuntime|Fatal signal| E Plaza" | tail -40 || true
    adb emu kill || true
    # Small previews in the build log, even when the artifact store is unavailable.
    for file in "$RUNNER_TEMP"/captures/*-cpu.txt "$RUNNER_TEMP"/captures/*-memory.txt; do
        test -f "$file" || continue
        echo "REPORT $(basename "$file")"
        if [[ "$file" == *cpu.txt ]]; then cat "$file"; else grep -E "TOTAL|Native Heap|Graphics" "$file" || true; fi
    done
    for img in "$RUNNER_TEMP"/captures/*.png; do
        test -s "$img" || continue
        echo "::group::Preview $(basename "$img")"
        base64 -w 2048 "$img" | sed 's/^/screenshot /'
        echo "::endgroup::"
    done
}
trap report EXIT
timeout 240 adb wait-for-device
timeout 240 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1;do sleep 2;done'
adb root || true
adb wait-for-device
adb shell wm density 320
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
# Use a single disposable certificate for both versions on the empty AVD.
curl --fail -L --retry 3 "https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v2.1.11/MiiPlaza-2.1.11.apk" -o "$RUNNER_TEMP/prior.apk"
echo "3d7d86a1c07f11fc94999c99905a48172ae5654516f82b555bd090147a2c8c2f  $RUNNER_TEMP/prior.apk" | sha256sum -c -
"$sdk/apksigner" sign --ks "$RUNNER_TEMP/test.p12" --ks-pass pass:testonly --out "$RUNNER_TEMP/old.apk" "$RUNNER_TEMP/prior.apk"
adb install -r "$RUNNER_TEMP/old.apk"
mkdir -p "$RUNNER_TEMP/captures"
measure() {
    adb shell am start -W -n fr.corbetq.plaza/.MainActivity
    sleep 12
    adb exec-out screencap -p > "$RUNNER_TEMP/captures/$1.png"
    adb shell dumpsys meminfo fr.corbetq.plaza > "$RUNNER_TEMP/captures/$1-memory.txt"
    adb shell 'pid=$(pidof fr.corbetq.plaza); for x in 1 2; do cat /proc/uptime; cat /proc/$pid/stat; test "$x" = 2 || sleep 10; done' > "$RUNNER_TEMP/captures/$1-cpu.txt" || true
    adb shell am force-stop fr.corbetq.plaza
}
measure v2
adb install -r "$RUNNER_TEMP/test.apk"
measure v3
python3 android/smoke.py "$RUNNER_TEMP/captures"
