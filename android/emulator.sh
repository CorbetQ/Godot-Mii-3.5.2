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
    echo disk.dataPartition.size=5120M >> "$avd"
fi
sdk="$ANDROID_HOME/build-tools/36.1.0"
if [[ -z "${SIGNED_APK:-}" ]]; then
    keytool -genkeypair -keystore "$RUNNER_TEMP/test.p12" -storepass testonly -alias test -dname CN=CI -keyalg RSA -validity 2
    "$sdk/apksigner" sign --ks "$RUNNER_TEMP/test.p12" --ks-pass pass:testonly --out "$RUNNER_TEMP/test.apk" android/build/outputs/apk/release/MiiPlaza-release-unsigned.apk
    SIGNED_APK="$RUNNER_TEMP/test.apk"
fi
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends libpulse0 libx11-xcb1 libnss3 libgl1 libxkbcommon0 libxcomposite1 libxcursor1 libxi6 libxkbfile1
sudo chgrp "$(id -gn)" /dev/kvm
sudo chmod g+rw /dev/kvm
adb start-server
"$ANDROID_HOME/emulator/emulator" -accel-check
"$ANDROID_HOME/emulator/emulator" -avd plaza -no-window -no-audio -no-snapshot -no-boot-anim -gpu swiftshader_indirect -skin 720x1480 -memory 2048 -no-metrics >"$RUNNER_TEMP/emu.log" 2>&1 &
emulator_pid=$!
report() {
    timeout 10 adb logcat -d -t 2000 2>/dev/null | grep -E "FATAL EXCEPTION| E AndroidRuntime|Fatal signal| E Plaza" | tail -40 || true
    timeout 10 adb emu kill || true
    tail -12 "$RUNNER_TEMP/emu.log" || true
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
echo "Waiting for Android"
for i in {1..100}; do
    kill -0 "$emulator_pid" || { tail -50 "$RUNNER_TEMP/emu.log"; exit 1; }
    if timeout 4 adb shell getprop sys.boot_completed 2>/dev/null | grep -q 1; then break; fi
    if ((i%10 == 0)); then tail -4 "$RUNNER_TEMP/emu.log"; fi
    sleep 2
done
timeout 8 adb shell getprop sys.boot_completed | grep -q 1
echo "Android ready"
timeout 20 adb root || true
timeout 30 adb wait-for-device
adb shell wm density 320
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
# The preflight uses one temporary certificate. Release builds install both original APKs.
curl --max-time 120 --fail -L --retry 3 "https://github.com/CorbetQ/Godot-Mii-3.5.2/releases/download/v2.1.11/MiiPlaza-2.1.11.apk" -o "$RUNNER_TEMP/prior.apk"
echo "3d7d86a1c07f11fc94999c99905a48172ae5654516f82b555bd090147a2c8c2f  $RUNNER_TEMP/prior.apk" | sha256sum -c -
if [[ -f "$RUNNER_TEMP/test.p12" ]]; then
    "$sdk/apksigner" sign --ks "$RUNNER_TEMP/test.p12" --ks-pass pass:testonly --out "$RUNNER_TEMP/old.apk" "$RUNNER_TEMP/prior.apk"
    timeout 90 adb install --no-streaming -r "$RUNNER_TEMP/old.apk"
else
    timeout 90 adb install --no-streaming -r "$RUNNER_TEMP/prior.apk"
fi
mkdir -p "$RUNNER_TEMP/captures"
measure() {
    timeout 45 adb shell am start -W -n fr.corbetq.plaza/.MainActivity
    sleep 12
    adb exec-out screencap -p > "$RUNNER_TEMP/captures/$1.png"
    adb shell dumpsys meminfo fr.corbetq.plaza > "$RUNNER_TEMP/captures/$1-memory.txt"
    adb shell dumpsys SurfaceFlinger --list | grep -i 'SurfaceView.*fr.corbetq.plaza' | head -1 > "$RUNNER_TEMP/layer" || true
    layer=$(tr -d '\r' < "$RUNNER_TEMP/layer")
    if [[ -n "$layer" ]]; then
        adb shell "dumpsys SurfaceFlinger --latency '$layer'" > "$RUNNER_TEMP/start-$1" || true
    fi
    adb shell 'pid=$(pidof fr.corbetq.plaza); for x in 1 2; do cat /proc/uptime; cat /proc/$pid/stat; test "$x" = 2 || sleep 10; done' > "$RUNNER_TEMP/captures/$1-cpu.txt" || true
    if [[ -n "$layer" ]]; then
        adb shell "dumpsys SurfaceFlinger --latency '$layer'" > "$RUNNER_TEMP/stop-$1" || true
        stamp=$(awk 'NF==3 && $1~/^[0-9]+$/ && $1>0 {if($1>t)t=$1} END{printf "%.0f", t+0}' "$RUNNER_TEMP/start-$1")
        awk -v since="$stamp" -v version="$1" 'NF==3 && $1~/^[0-9]+$/ && $1>since {n++} END{if(since>0)print version, "new SurfaceView timestamps in 10 s (128 max)", n+0}' "$RUNNER_TEMP/stop-$1"
    fi
    adb shell am force-stop fr.corbetq.plaza
}
measure v2
timeout 90 adb install --no-streaming -r "$SIGNED_APK"
measure v3
python3 android/smoke.py "$RUNNER_TEMP/captures"
